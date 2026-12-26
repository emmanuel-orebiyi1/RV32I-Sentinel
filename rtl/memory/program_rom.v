
`timescale 1ns/1ps

module program_rom (
    input  wire        clk,
    input  wire [9:0]  addr,
    output reg  [31:0] rdata
);

    reg [31:0] mem [0:1023];

    integer i;

    // Initialise unused ROM locations with RISC-V NOPs.
    // Load the actual firmware image afterward.
    initial begin
        for (i = 0; i < 1024; i = i + 1)
            mem[i] = 32'h00000013;

        $readmemh("firmware/firmware.hex", mem);
    end

    // Synchronous ROM read.
    // Intended for inference as Cyclone II embedded memory.
    always @(posedge clk) begin
        rdata <= mem[addr];
    end

endmodule
