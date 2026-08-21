`timescale 1ns/1ps

module cache_controller_tb;

    //========================================================
    // PARAMETERS
    //========================================================

    parameter ADDR_WIDTH = 32;
    parameter DATA_WIDTH = 32;

    //========================================================
    // CLOCK / RESET
    //========================================================

    reg clk;
    reg reset;

    //========================================================
    // CPU INTERFACE
    //========================================================

    reg                   cpu_valid;
    reg                   cpu_write;
    reg  [ADDR_WIDTH-1:0] cpu_addr;
    reg  [DATA_WIDTH-1:0] cpu_wdata;

    wire [DATA_WIDTH-1:0] cpu_rdata;
    wire                  cpu_ready;

    //========================================================
    // MEMORY INTERFACE
    //========================================================

    wire                  mem_valid;
    wire                  mem_write;
    wire [ADDR_WIDTH-1:0] mem_addr;
    wire [DATA_WIDTH-1:0] mem_wdata;

    reg  [DATA_WIDTH-1:0] mem_rdata;
    reg                   mem_ready;

    //========================================================
    // STATUS
    //========================================================

    wire cache_hit;
    wire cache_miss;

    //========================================================
    // MEMORY MODEL
    //========================================================

    reg [DATA_WIDTH-1:0] main_memory [0:4095];

    integer i;

    //========================================================
    // DUT
    //========================================================

    cache_controller #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .NUM_LINES(16),
        .WORDS_PER_LINE(4)
    ) dut (

        .clk(clk),
        .reset(reset),

        .cpu_valid(cpu_valid),
        .cpu_write(cpu_write),
        .cpu_addr(cpu_addr),
        .cpu_wdata(cpu_wdata),

        .cpu_rdata(cpu_rdata),
        .cpu_ready(cpu_ready),

        .mem_valid(mem_valid),
        .mem_write(mem_write),
        .mem_addr(mem_addr),
        .mem_wdata(mem_wdata),

        .mem_rdata(mem_rdata),
        .mem_ready(mem_ready),

        .cache_hit(cache_hit),
        .cache_miss(cache_miss)
    );

    //========================================================
    // CLOCK
    //========================================================

    always #5 clk = ~clk;

    //========================================================
    // MAIN MEMORY
    //========================================================

    always @(*) begin

        mem_ready = 1'b1;

        if (mem_addr[13:2] < 4096)
            mem_rdata = main_memory[mem_addr[13:2]];
        else
            mem_rdata = 32'h00000000;

    end

    // Perform memory writes
    always @(posedge clk) begin

        if (mem_valid && mem_write) begin

            if (mem_addr[13:2] < 4096) begin

                main_memory[mem_addr[13:2]] <= mem_wdata;

                $display(
                    "[MEM WRITE] Address = %h Data = %h",
                    mem_addr,
                    mem_wdata
                );

            end
        end
    end

    //========================================================
    // TASK: CPU READ
    //========================================================

    task cpu_read;
        input [31:0] address;

        begin

            @(posedge clk);

            cpu_valid <= 1'b1;
            cpu_write <= 1'b0;
            cpu_addr  <= address;
            cpu_wdata <= 32'h00000000;

            wait(cpu_ready);

            @(posedge clk);

            cpu_valid <= 1'b0;

            $display(
                "[CPU READ] Address = %h Data = %h",
                address,
                cpu_rdata
            );

        end
    endtask

    //========================================================
    // TASK: CPU WRITE
    //========================================================

    task cpu_write_data;
        input [31:0] address;
        input [31:0] data;

        begin

            @(posedge clk);

            cpu_valid <= 1'b1;
            cpu_write <= 1'b1;
            cpu_addr  <= address;
            cpu_wdata <= data;

            wait(cpu_ready);

            @(posedge clk);

            cpu_valid <= 1'b0;

            $display(
                "[CPU WRITE] Address = %h Data = %h",
                address,
                data
            );

        end
    endtask

    //========================================================
    // TEST SEQUENCE
    //========================================================

    initial begin

        // Initialize
        clk       = 1'b0;
        reset     = 1'b1;

        cpu_valid = 1'b0;
        cpu_write = 1'b0;
        cpu_addr  = 32'h00000000;
        cpu_wdata = 32'h00000000;

        // Initialize memory
        for (i = 0; i < 4096; i = i + 1)
            main_memory[i] = 32'h10000000 + i;

        // Create known memory contents
        main_memory[0] = 32'hAAAA0000;
        main_memory[1] = 32'hAAAA0001;
        main_memory[2] = 32'hAAAA0002;
        main_memory[3] = 32'hAAAA0003;

        main_memory[64] = 32'hBBBB0000;
        main_memory[65] = 32'hBBBB0001;
        main_memory[66] = 32'hBBBB0002;
        main_memory[67] = 32'hBBBB0003;

        // Reset
        #20;
        reset = 1'b0;

        $display("----------------------------------------");
        $display("CACHE CONTROLLER TEST START");
        $display("----------------------------------------");

        //====================================================
        // TEST 1: READ MISS
        //====================================================

        $display("");
        $display("TEST 1: READ MISS");

        cpu_read(32'h00000000);

        //====================================================
        // TEST 2: READ HIT
        //====================================================

        $display("");
        $display("TEST 2: READ HIT");

        cpu_read(32'h00000000);

        //====================================================
        // TEST 3: READ ANOTHER WORD IN SAME LINE
        //====================================================

        $display("");
        $display("TEST 3: READ SECOND WORD");

        cpu_read(32'h00000004);

        //====================================================
        // TEST 4: WRITE HIT
        //====================================================

        $display("");
        $display("TEST 4: WRITE HIT");

        cpu_write_data(
            32'h00000004,
            32'hDEADBEEF
        );

        //====================================================
        // TEST 5: READ BACK WRITTEN DATA
        //====================================================

        $display("");
        $display("TEST 5: READ WRITTEN DATA");

        cpu_read(32'h00000004);

        //====================================================
        // TEST 6: ACCESS CONFLICTING CACHE LINE
        //
        // 0x00000000 and 0x00000100 have the same
        // index for this cache configuration.
        //====================================================

        $display("");
        $display("TEST 6: CACHE LINE REPLACEMENT");

        cpu_read(32'h00000100);

        //====================================================
        // TEST 7: READ ORIGINAL ADDRESS AGAIN
        // This should cause another miss.
        //====================================================

        $display("");
        $display("TEST 7: READ ORIGINAL ADDRESS");

        cpu_read(32'h00000000);

        //====================================================
        // FINISH
        //====================================================

        #50;

        $display("");
        $display("----------------------------------------");
        $display("CACHE CONTROLLER TEST COMPLETE");
        $display("----------------------------------------");

        $finish;

    end

    //========================================================
    // WAVEFORM
    //========================================================

    initial begin

        $dumpfile("cache_controller.vcd");

        $dumpvars(0, cache_controller_tb);

    end

endmodule