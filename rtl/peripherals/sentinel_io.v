
`timescale 1ns/1ps

module sentinel_io (
    input  wire        clk,
    input  wire        resetn,

    // Sensor input
    input  wire [7:0]  sensor_input,
    output wire [31:0] sensor_data,

    // Equipment control
    input  wire        control_write,
    input  wire [31:0] control_wdata,
    output wire        equipment_state,
    output wire        equipment_led,

    // Diagnostic display
    input  wire [15:0] display_data,
    output wire [6:0]  HEX0,
    output wire [6:0]  HEX1,
    output wire [6:0]  HEX2,
    output wire [6:0]  HEX3
);

    // Sensor interface
    sensor_interface sensor_unit (
        .sensor_input(sensor_input),
        .sensor_data(sensor_data)
    );

    // Equipment controller
    equipment_controller equipment_unit (
        .clk(clk),
        .resetn(resetn),
        .control_write(control_write),
        .control_wdata(control_wdata),
        .equipment_state(equipment_state),
        .equipment_led(equipment_led)
    );

    // Seven-segment hexadecimal decoder
    function [6:0] hex_to_7seg;
        input [3:0] value;
        begin
            case (value)
                4'h0: hex_to_7seg = 7'b1000000;
                4'h1: hex_to_7seg = 7'b1111001;
                4'h2: hex_to_7seg = 7'b0100100;
                4'h3: hex_to_7seg = 7'b0110000;
                4'h4: hex_to_7seg = 7'b0011001;
                4'h5: hex_to_7seg = 7'b0010010;
                4'h6: hex_to_7seg = 7'b0000010;
                4'h7: hex_to_7seg = 7'b1111000;
                4'h8: hex_to_7seg = 7'b0000000;
                4'h9: hex_to_7seg = 7'b0010000;
                4'hA: hex_to_7seg = 7'b0001000;
                4'hB: hex_to_7seg = 7'b0000011;
                4'hC: hex_to_7seg = 7'b1000110;
                4'hD: hex_to_7seg = 7'b0100001;
                4'hE: hex_to_7seg = 7'b0000110;
                4'hF: hex_to_7seg = 7'b0001110;
                default: hex_to_7seg = 7'b1111111;
            endcase
        end
    endfunction

    assign HEX0 = hex_to_7seg(display_data[3:0]);
    assign HEX1 = hex_to_7seg(display_data[7:4]);
    assign HEX2 = hex_to_7seg(display_data[11:8]);
    assign HEX3 = hex_to_7seg(display_data[15:12]);

endmodule
