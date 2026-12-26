`timescale 1ns/1ps

module tb_sentinel_io;

  reg         clk;
  reg         resetn;
  reg  [7:0]  sensor_input;
  reg         control_write;
  reg  [31:0] control_wdata;
  reg  [15:0] display_data;

  wire [31:0] sensor_data;
  wire        equipment_state;
  wire        equipment_led;
  wire [6:0]  HEX0, HEX1, HEX2, HEX3;

  integer errors;

  sentinel_io dut (
    .clk             (clk),
    .resetn          (resetn),
    .sensor_input    (sensor_input),
    .sensor_data     (sensor_data),
    .control_write   (control_write),
    .control_wdata   (control_wdata),
    .equipment_state (equipment_state),
    .equipment_led   (equipment_led),
    .display_data    (display_data),
    .HEX0            (HEX0),
    .HEX1            (HEX1),
    .HEX2            (HEX2),
    .HEX3            (HEX3)
  );

  always #5 clk = ~clk;

  initial begin
    clk           = 0;
    resetn        = 0;
    sensor_input  = 0;
    control_write = 0;
    control_wdata = 0;
    display_data  = 0;
    errors        = 0;

    #12;

    // Test 1: Sensor forwarding
    sensor_input = 8'hA5;
    #1;
    if (sensor_data === 32'h000000A5)
      $display("PASS: Integrated sensor interface.");
    else begin
      $display("FAIL: Sensor data = %h", sensor_data);
      errors = errors + 1;
    end

    // Test 2: Equipment reset
    if (equipment_state === 0 && equipment_led === 0)
      $display("PASS: Integrated equipment reset.");
    else begin
      $display("FAIL: Equipment reset.");
      errors = errors + 1;
    end

    // Test 3: Equipment activation
    resetn = 1;
    @(negedge clk);
    control_write = 1;
    control_wdata = 32'h00000001;

    @(posedge clk);
    #1;
    if (equipment_state === 1 && equipment_led === 1)
      $display("PASS: Integrated equipment activation.");
    else begin
      $display("FAIL: Equipment activation.");
      errors = errors + 1;
    end

    // Test 4: Equipment deactivation
    @(negedge clk);
    control_wdata = 32'h00000000;

    @(posedge clk);
    #1;
    if (equipment_state === 0 && equipment_led === 0)
      $display("PASS: Integrated equipment deactivation.");
    else begin
      $display("FAIL: Equipment deactivation.");
      errors = errors + 1;
    end

    // Test 5: HEX0 displays F
    control_write = 0;
    display_data  = 16'h000F;
    #1;
    if (HEX0 === 7'b0001110)
      $display("PASS: HEX0 hexadecimal F.");
    else begin
      $display("FAIL: HEX0 pattern = %b", HEX0);
      errors = errors + 1;
    end

    // Test 6: Four-digit display
    display_data = 16'h1A2F;
    #1;
    if ((HEX3 === 7'b1111001) &&
        (HEX2 === 7'b0001000) &&
        (HEX1 === 7'b0100100) &&
        (HEX0 === 7'b0001110))
      $display("PASS: Four-digit HEX display.");
    else begin
      $display("FAIL: Four-digit HEX display.");
      errors = errors + 1;
    end

    $display("--------------------------------");
    if (errors == 0)
      $display("ALL SENTINEL I/O TESTS PASSED.");
    else
      $display("SENTINEL I/O TESTS FAILED: %0d error(s).", errors);
    $display("--------------------------------");

    $finish;
  end

endmodule