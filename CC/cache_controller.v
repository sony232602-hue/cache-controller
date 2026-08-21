`timescale 1ns/1ps

module cache_controller #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32,
    parameter NUM_LINES  = 16,
    parameter WORDS_PER_LINE = 4
)(
    input  wire                  clk,
    input  wire                  reset,

    //========================================================
    // CPU INTERFACE
    //========================================================
    input  wire                  cpu_valid,
    input  wire                  cpu_write,
    input  wire [ADDR_WIDTH-1:0] cpu_addr,
    input  wire [DATA_WIDTH-1:0] cpu_wdata,

    output reg  [DATA_WIDTH-1:0] cpu_rdata,
    output reg                   cpu_ready,

    //========================================================
    // MAIN MEMORY INTERFACE
    //========================================================
    output reg                   mem_valid,
    output reg                   mem_write,
    output reg  [ADDR_WIDTH-1:0] mem_addr,
    output reg  [DATA_WIDTH-1:0] mem_wdata,

    input  wire [DATA_WIDTH-1:0] mem_rdata,
    input  wire                  mem_ready,

    //========================================================
    // STATUS
    //========================================================
    output reg                   cache_hit,
    output reg                   cache_miss
);

    //========================================================
    // CACHE ORGANIZATION
    //
    // 32-bit byte address
    //
    // [31:8] TAG   = 24 bits
    // [7:4]  INDEX = 4 bits  -> 16 cache lines
    // [3:2]  WORD  = 2 bits  -> 4 words/line
    // [1:0]  BYTE  = 2 bits
    //========================================================

    localparam TAG_WIDTH = ADDR_WIDTH - 8;

    //========================================================
    // CACHE STORAGE
    //========================================================

    reg [DATA_WIDTH-1:0] data_array [0:NUM_LINES-1][0:WORDS_PER_LINE-1];
    reg [TAG_WIDTH-1:0]  tag_array  [0:NUM_LINES-1];

    reg valid_array [0:NUM_LINES-1];
    reg dirty_array [0:NUM_LINES-1];

    //========================================================
    // FSM STATES
    //========================================================

    localparam STATE_IDLE     = 3'd0;
    localparam STATE_LOOKUP   = 3'd1;
    localparam STATE_WRITEBACK = 3'd2;
    localparam STATE_REFILL   = 3'd3;
    localparam STATE_COMPLETE = 3'd4;

    reg [2:0] state;

    //========================================================
    // SAVED CPU REQUEST
    //========================================================

    reg [ADDR_WIDTH-1:0] request_addr;
    reg                   request_write;
    reg [DATA_WIDTH-1:0] request_wdata;

    reg [3:0] request_index;
    reg [1:0] request_word;
    reg [TAG_WIDTH-1:0] request_tag;

    //========================================================
    // VICTIM INFORMATION
    //========================================================

    reg [TAG_WIDTH-1:0] victim_tag;

    // Current word being transferred during
    // write-back/refill
    reg [1:0] transfer_word;

    integer i;
    integer j;

    //========================================================
    // ADDRESS GENERATION
    //========================================================

    wire [ADDR_WIDTH-1:0] request_line_base =
        {request_addr[ADDR_WIDTH-1:4], 4'b0000};

    wire [ADDR_WIDTH-1:0] victim_line_base =
        {victim_tag, request_index, 4'b0000};

    //========================================================
    // MAIN FSM
    //========================================================

    always @(posedge clk or posedge reset) begin

        if (reset) begin

            state       <= STATE_IDLE;

            cpu_rdata   <= {DATA_WIDTH{1'b0}};
            cpu_ready   <= 1'b0;

            mem_valid   <= 1'b0;
            mem_write   <= 1'b0;
            mem_addr    <= {ADDR_WIDTH{1'b0}};
            mem_wdata   <= {DATA_WIDTH{1'b0}};

            cache_hit   <= 1'b0;
            cache_miss  <= 1'b0;

            request_addr  <= 0;
            request_write <= 0;
            request_wdata <= 0;

            request_index <= 0;
            request_word  <= 0;
            request_tag   <= 0;

            victim_tag   <= 0;
            transfer_word <= 0;

            // Invalidate cache
            for (i = 0; i < NUM_LINES; i = i + 1) begin
                valid_array[i] <= 1'b0;
                dirty_array[i] <= 1'b0;
                tag_array[i]   <= 0;

                for (j = 0; j < WORDS_PER_LINE; j = j + 1) begin
                    data_array[i][j] <= 0;
                end
            end

        end else begin

            // Default one-cycle signals
            cpu_ready  <= 1'b0;
            cache_hit  <= 1'b0;
            cache_miss <= 1'b0;

            case (state)

                //================================================
                // IDLE
                //================================================
                STATE_IDLE: begin

                    mem_valid <= 1'b0;

                    if (cpu_valid) begin

                        // Capture CPU request
                        request_addr  <= cpu_addr;
                        request_write <= cpu_write;
                        request_wdata <= cpu_wdata;

                        request_index <= cpu_addr[7:4];
                        request_word  <= cpu_addr[3:2];
                        request_tag   <= cpu_addr[ADDR_WIDTH-1:8];

                        state <= STATE_LOOKUP;
                    end
                end

                //================================================
                // LOOKUP
                //================================================
                STATE_LOOKUP: begin

                    if (valid_array[request_index] &&
                        tag_array[request_index] == request_tag) begin

                        //========================================
                        // CACHE HIT
                        //========================================

                        cache_hit <= 1'b1;

                        if (request_write) begin

                            // Write hit
                            data_array[request_index][request_word]
                                <= request_wdata;

                            dirty_array[request_index] <= 1'b1;

                        end else begin

                            // Read hit
                            cpu_rdata <=
                                data_array[request_index][request_word];
                        end

                        state <= STATE_COMPLETE;

                    end else begin

                        //========================================
                        // CACHE MISS
                        //========================================

                        cache_miss <= 1'b1;

                        // Save old tag for possible write-back
                        victim_tag <= tag_array[request_index];

                        transfer_word <= 2'd0;

                        // If existing line is valid and dirty,
                        // write it back first.
                        if (valid_array[request_index] &&
                            dirty_array[request_index]) begin

                            state <= STATE_WRITEBACK;

                        end else begin

                            // No write-back required
                            state <= STATE_REFILL;

                        end
                    end
                end

                //================================================
                // WRITE BACK
                //================================================
                STATE_WRITEBACK: begin

                    mem_valid <= 1'b1;
                    mem_write <= 1'b1;

                    // Address of old cache line
                    mem_addr <= victim_line_base +
                                (transfer_word << 2);

                    mem_wdata <=
                        data_array[request_index][transfer_word];

                    if (mem_ready) begin

                        if (transfer_word == WORDS_PER_LINE-1) begin

                            transfer_word <= 2'd0;

                            // Old line has been written back
                            dirty_array[request_index] <= 1'b0;

                            state <= STATE_REFILL;

                        end else begin

                            transfer_word <= transfer_word + 1'b1;
                        end
                    end
                end

                //================================================
                // REFILL
                //================================================
                STATE_REFILL: begin

                    mem_valid <= 1'b1;
                    mem_write <= 1'b0;

                    // Address of new cache line
                    mem_addr <= request_line_base +
                                (transfer_word << 2);

                    if (mem_ready) begin

                        data_array[request_index][transfer_word]
                            <= mem_rdata;

                        if (transfer_word == WORDS_PER_LINE-1) begin

                            // Update tag and valid bit
                            tag_array[request_index]
                                <= request_tag;

                            valid_array[request_index] <= 1'b1;

                            dirty_array[request_index] <= 1'b0;

                            transfer_word <= 2'd0;

                            state <= STATE_COMPLETE;

                        end else begin

                            transfer_word <= transfer_word + 1'b1;
                        end
                    end
                end

                //================================================
                // COMPLETE
                //================================================
                STATE_COMPLETE: begin

                    mem_valid <= 1'b0;

                    // For a write miss, write the requested data
                    // after the cache line has been refilled.
                    if (request_write) begin

                        data_array[request_index][request_word]
                            <= request_wdata;

                        dirty_array[request_index] <= 1'b1;

                    end else begin

                        // For a read miss, return requested word.
                        //
                        // If this is the last refill cycle,
                        // the requested word may be in the array
                        // being updated. Handle the normal case
                        // by using the refill data when necessary.
                        if (request_word == transfer_word &&
                            state == STATE_COMPLETE) begin

                            cpu_rdata <=
                                data_array[request_index][request_word];
                        end else begin

                            cpu_rdata <=
                                data_array[request_index][request_word];
                        end
                    end

                    cpu_ready <= 1'b1;

                    state <= STATE_IDLE;
                end

                default: begin
                    state <= STATE_IDLE;
                end

            endcase
        end
    end

endmodule