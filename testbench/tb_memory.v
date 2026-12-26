
`timescale 1ns/1ps

module tb_memory;

    reg clk;

    reg [9:0] rom_addr;
    wire [31:0] rom_rdata;

    reg [9:0] ram_addr;
    reg [31:0] ram_wdata;
    reg [3:0] ram_wstrb;
    reg ram_write_en;
    wire [31:0] ram_rdata;

    reg [5:0] prot_addr;
    reg [31:0] prot_wdata;
    reg [3:0] prot_wstrb;
    reg prot_write_en;
    wire [31:0] prot_rdata;

    program_rom rom (
		.addr(rom_addr),
		.rdata(rom_rdata)
	);

    data_ram ram (
        .clk(clk),
        .addr(ram_addr),
        .wdata(ram_wdata),
        .wstrb(ram_wstrb),
        .write_en(ram_write_en),
        .rdata(ram_rdata)
    );

    protected_ram protected_memory (
        .clk(clk),
        .addr(prot_addr),
        .wdata(prot_wdata),
        .wstrb(prot_wstrb),
        .write_en(prot_write_en),
        .rdata(prot_rdata)
    );

    initial begin
        clk = 0;
        forever #10 clk = ~clk;
    end

    initial begin

        rom_addr = 0;

        ram_addr = 0;
        ram_wdata = 0;
        ram_wstrb = 0;
        ram_write_en = 0;

        prot_addr = 0;
        prot_wdata = 0;
        prot_wstrb = 0;
        prot_write_en = 0;

        // --------------------------------
        // TEST 1: Firmware ROM
        // --------------------------------

        #5;

        if (rom_rdata === 32'h00500093)
            $display("PASS: ROM firmware loaded.");
        else
            $display("FAIL: ROM returned %h", rom_rdata);

        // --------------------------------
        // TEST 2: Operational RAM
        // Full-word write
        // --------------------------------

        @(negedge clk);

        ram_addr = 10'd10;
        ram_wdata = 32'hAABBCCDD;
        ram_wstrb = 4'b1111;
        ram_write_en = 1'b1;

        @(negedge clk);

        ram_write_en = 1'b0;
        ram_wstrb = 4'b0000;

        if (ram_rdata === 32'hAABBCCDD)
            $display("PASS: Operational RAM full-word write.");
        else
            $display("FAIL: Operational RAM returned %h",
                     ram_rdata);

        // --------------------------------
        // TEST 3: Operational RAM
        // Partial-byte write
        // --------------------------------

        @(negedge clk);

        ram_wdata = 32'h00001100;
        ram_wstrb = 4'b0010;
        ram_write_en = 1'b1;

        @(negedge clk);

        ram_write_en = 1'b0;
        ram_wstrb = 4'b0000;

        if (ram_rdata === 32'hAABB11DD)
            $display("PASS: Operational RAM byte write.");
        else
            $display("FAIL: RAM byte result = %h", ram_rdata);

        // --------------------------------
        // TEST 4: Protected RAM
        // Full-word write
        // --------------------------------

        @(negedge clk);

        prot_addr = 6'd3;
        prot_wdata = 32'h12345678;
        prot_wstrb = 4'b1111;
        prot_write_en = 1'b1;

        @(negedge clk);

        prot_write_en = 1'b0;
        prot_wstrb = 4'b0000;

        if (prot_rdata === 32'h12345678)
            $display("PASS: Protected RAM full-word write.");
        else
            $display("FAIL: Protected RAM returned %h",
                     prot_rdata);

        // --------------------------------
        // TEST 5: Protected RAM
        // Partial-byte write
        // --------------------------------

        @(negedge clk);

        prot_wdata = 32'h0000AA00;
        prot_wstrb = 4'b0010;
        prot_write_en = 1'b1;

        @(negedge clk);

        prot_write_en = 1'b0;
        prot_wstrb = 4'b0000;

        if (prot_rdata === 32'h1234AA78)
            $display("PASS: Protected RAM byte write.");
        else
            $display("FAIL: Protected RAM byte result = %h",
                     prot_rdata);

        $display("--------------------------------");
        $display("Phase 2.1 Memory Test Complete");
        $display("--------------------------------");

        $finish;
    end

endmodule
