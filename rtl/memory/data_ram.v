
module data_ram (
    input  wire        clk,

    input  wire [9:0]  addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    input  wire        write_en,

    output reg  [31:0] rdata
);

    // Four independent byte-wide memory banks.
    // Each bank is intended to map to Cyclone II M4K memory.

    // synthesis ramstyle = "M4K"
    reg [7:0] mem0 [0:1023];

    // synthesis ramstyle = "M4K"
    reg [7:0] mem1 [0:1023];

    // synthesis ramstyle = "M4K"
    reg [7:0] mem2 [0:1023];

    // synthesis ramstyle = "M4K"
    reg [7:0] mem3 [0:1023];

    always @(posedge clk) begin

        // Synchronous read from all four banks.
        rdata[7:0]   <= mem0[addr];
        rdata[15:8]  <= mem1[addr];
        rdata[23:16] <= mem2[addr];
        rdata[31:24] <= mem3[addr];

        // Independent byte-enabled writes.
        if (write_en) begin
            if (wstrb[0])
                mem0[addr] <= wdata[7:0];

            if (wstrb[1])
                mem1[addr] <= wdata[15:8];

            if (wstrb[2])
                mem2[addr] <= wdata[23:16];

            if (wstrb[3])
                mem3[addr] <= wdata[31:24];
        end

    end

endmodule
