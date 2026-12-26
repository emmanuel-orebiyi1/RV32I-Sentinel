`timescale 1ns/1ps

module tb_sentinel_uart_rx;

  reg        clk;
  reg        resetn;
  reg        rx;

  wire [7:0] data_out;
  wire       data_valid;
  wire       framing_error;

  localparam integer BIT_TIME = 8680;

  integer received_count;
  integer framing_errors;
  integer errors;

  reg [7:0] last_byte;

  sentinel_uart_rx #(
    .CLK_FREQ  (50000000),
    .BAUD_RATE (115200)
  ) dut (
    .clk           (clk),
    .resetn        (resetn),
    .rx            (rx),
    .data_out      (data_out),
    .data_valid    (data_valid),
    .framing_error (framing_error)
  );

  always #10 clk = ~clk;

  // Capture received bytes and framing errors.
  always @(posedge clk) begin
    if (data_valid) begin
      received_count = received_count + 1;
      last_byte      = data_out;
    end

    if (framing_error)
      framing_errors = framing_errors + 1;
  end

  // Send one UART byte, LSB first.
  task send_uart_byte;
    input [7:0] value;
    input       stop_bit;

    integer i;

    begin
      @(negedge clk);
      rx = 1'b0;

      #(BIT_TIME);

      for (i = 0; i < 8; i = i + 1) begin
        rx = value[i];
        #(BIT_TIME);
      end

      rx = stop_bit;
      #(BIT_TIME);

      rx = 1'b1;
      #(BIT_TIME);
    end
  endtask

  initial begin
    clk            = 0;
    resetn         = 0;
    rx             = 1;

    received_count = 0;
    framing_errors = 0;
    errors         = 0;
    last_byte      = 0;

    repeat (5) @(posedge clk);

    @(negedge clk);
    resetn = 1;

    // Allow synchroniser to settle.
    repeat (5) @(posedge clk);

    // ====================================
    // TEST 1: Receive 0xA5
    // ====================================
    send_uart_byte(8'hA5, 1'b1);

    wait (received_count == 1);
    #1;

    if (last_byte === 8'hA5)
      $display("PASS: UART received 0xA5.");
    else begin
      $display("FAIL: Expected A5, received %h", last_byte);
      errors = errors + 1;
    end

    // ====================================
    // TEST 2: Receive 0x3C
    // ====================================
    send_uart_byte(8'h3C, 1'b1);

    wait (received_count == 2);
    #1;

    if (last_byte === 8'h3C)
      $display("PASS: UART received 0x3C.");
    else begin
      $display("FAIL: Expected 3C, received %h", last_byte);
      errors = errors + 1;
    end

    // ====================================
    // TEST 3: Invalid stop bit
    // ====================================
    send_uart_byte(8'h55, 1'b0);

    wait (framing_errors == 1);
    #1;

    if (received_count == 2)
      $display("PASS: Invalid stop bit rejected.");
    else begin
      $display("FAIL: Invalid frame was accepted.");
      errors = errors + 1;
    end

    // ====================================
    // Final result
    // ====================================
    $display("--------------------------------");

    if (errors == 0)
      $display("ALL UART RECEIVER TESTS PASSED.");
    else
      $display("UART RECEIVER TEST FAILED: %0d error(s).",
               errors);

    $display("Valid bytes received: %0d", received_count);
    $display("Framing errors:       %0d", framing_errors);

    $display("--------------------------------");

    $finish;
  end

endmodule