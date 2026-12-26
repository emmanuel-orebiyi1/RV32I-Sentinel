
`timescale 1ns/1ps

module tb_cpu_smoke;

    reg clk;
    reg resetn;

    wire mem_valid;
    wire mem_instr;
    wire mem_ready;

    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;
    wire [31:0] mem_rdata;

    wire trace_valid;
    wire [35:0] trace_data;
    wire trap;

    reg [31:0] mem [0:4095];

    integer i;
    integer cycles;
    integer trace_count;

    // Clock: 20 ns period (50 MHz)
    initial begin
        clk = 1'b0;
        forever #10 clk = ~clk;
    end

    // Simple combinational memory response
    assign mem_ready = mem_valid;
    assign mem_rdata = mem[mem_addr[13:2]];

    // Processor wrapper
    sentinel_cpu dut (
        .clk(clk),
        .resetn(resetn),

        .mem_valid(mem_valid),
        .mem_instr(mem_instr),
        .mem_ready(mem_ready),

        .mem_addr(mem_addr),
        .mem_wdata(mem_wdata),
        .mem_wstrb(mem_wstrb),
        .mem_rdata(mem_rdata),

        .trace_valid(trace_valid),
        .trace_data(trace_data),
        .trap(trap)
    );

    // Initialize memory and program
    initial begin

        for (i = 0; i < 4096; i = i + 1)
            mem[i] = 32'h00000013; // NOP

        // addi x1, x0, 5
        mem[0] = 32'h00500093;

        // addi x2, x0, 7
        mem[1] = 32'h00700113;

        // add x3, x1, x2
        mem[2] = 32'h002081B3;

        // lui x4, 0x1
        mem[3] = 32'h00001237;

        // sw x3, 0(x4)
        mem[4] = 32'h00322023;

        // jal x0, 0
        mem[5] = 32'h0000006F;

        resetn = 1'b0;
        cycles = 0;
        trace_count = 0;

        repeat (5) @(posedge clk);
        resetn = 1'b1;

        // Run the processor
        repeat (200) begin
            @(posedge clk);
            cycles = cycles + 1;

            if (trace_valid)
                trace_count = trace_count + 1;

            if (trap) begin
                $display("FAIL: Processor entered trap.");
                $finish;
            end
        end

        $display("--------------------------------");
        $display("RV32I-Sentinel Phase 1 Smoke Test");
        $display("--------------------------------");
        $display("Cycles executed: %0d", cycles);
        $display("Trace events:    %0d", trace_count);
        $display("Memory[0x1000]:  %0d", mem[1024]);

        if (mem[1024] == 32'd12) begin
            $display("PASS: Processor executed the program.");
        end
        else begin
            $display("FAIL: Expected 12, received %0d",
                     mem[1024]);
        end

        $display("--------------------------------");
        $finish;
    end

    // Complete writes at the rising clock edge
    always @(posedge clk) begin
        if (resetn && mem_valid && mem_ready &&
            !mem_instr && (|mem_wstrb)) begin

            if (mem_wstrb[0])
                mem[mem_addr[13:2]][7:0]
                    <= mem_wdata[7:0];

            if (mem_wstrb[1])
                mem[mem_addr[13:2]][15:8]
                    <= mem_wdata[15:8];

            if (mem_wstrb[2])
                mem[mem_addr[13:2]][23:16]
                    <= mem_wdata[23:16];

            if (mem_wstrb[3])
                mem[mem_addr[13:2]][31:24]
                    <= mem_wdata[31:24];
        end
    end

endmodule