
module protected_ram (
    input  wire        clk,

    input  wire [5:0]  addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    input  wire        write_en,

    output reg  [31:0] rdata
);

    // Force implementation in an embedded M4K memory block.
    // synthesis ramstyle = "M4K"
    reg [31:0] mem [0:63];

    // Synchronous read and byte-enabled write.
    always @(posedge clk) begin

        rdata <= mem[addr];

        if (write_en) begin

            if (wstrb[0])
                mem[addr][7:0] <= wdata[7:0];

            if (wstrb[1])
                mem[addr][15:8] <= wdata[15:8];

            if (wstrb[2])
                mem[addr][23:16] <= wdata[23:16];

            if (wstrb[3])
                mem[addr][31:24] <= wdata[31:24];

        end

    end

endmodule
