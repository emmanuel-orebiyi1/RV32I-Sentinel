`timescale 1ns/1ps

module tb_sensor_interface;

  reg  [7:0]  sensor_input;
  wire [31:0] sensor_data;

  integer errors;

  sensor_interface dut (
    .sensor_input (sensor_input),
    .sensor_data  (sensor_data)
  );

  initial begin
    errors       = 0;
    sensor_input = 8'h00;

    // Test 1: Zero input
    #10;
    if (sensor_data === 32'h00000000)
      $display("PASS: Zero sensor input.");
    else begin
      $display("FAIL: Zero input returned %h", sensor_data);
      errors = errors + 1;
    end

    // Test 2: Maximum input
    sensor_input = 8'hFF;
    #10;
    if (sensor_data === 32'h000000FF)
      $display("PASS: Maximum sensor input.");
    else begin
      $display("FAIL: Maximum input returned %h", sensor_data);
      errors = errors + 1;
    end

    // Test 3: Mixed bit pattern
    sensor_input = 8'hA5;
    #10;
    if (sensor_data === 32'h000000A5)
      $display("PASS: Mixed sensor input.");
    else begin
      $display("FAIL: Mixed input returned %h", sensor_data);
      errors = errors + 1;
    end

    // Test 4: Another mixed bit pattern
    sensor_input = 8'h3C;
    #10;
    if (sensor_data === 32'h0000003C)
      $display("PASS: Sensor input updates correctly.");
    else begin
      $display("FAIL: Updated input returned %h", sensor_data);
      errors = errors + 1;
    end

    $display("--------------------------------");
    if (errors == 0)
      $display("ALL SENSOR TESTS PASSED.");
    else
      $display("SENSOR TESTS FAILED: %0d error(s).", errors);
    $display("--------------------------------");

    $finish;
  end

endmodule