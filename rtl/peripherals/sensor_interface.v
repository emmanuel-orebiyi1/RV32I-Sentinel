
`timescale 1ns/1ps

module sensor_interface (
    input  wire [7:0]  sensor_input,
    output wire [31:0] sensor_data
);

    // Convert the 8-bit sensor input into a 32-bit
    // memory-mapped value.
    assign sensor_data = {24'b0, sensor_input};

endmodule
