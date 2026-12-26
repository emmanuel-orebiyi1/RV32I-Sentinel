
`timescale 1ns/1ps

module equipment_controller (
    input  wire        clk,
    input  wire        resetn,
    input  wire        control_write,
    input  wire [31:0] control_wdata,
    output reg         equipment_state,
    output wire        equipment_led
);

    always @(posedge clk or negedge resetn) begin
        if (!resetn)
            equipment_state <= 1'b0;
        else if (control_write)
            equipment_state <= control_wdata[0];
    end

    assign equipment_led = equipment_state;

endmodule
