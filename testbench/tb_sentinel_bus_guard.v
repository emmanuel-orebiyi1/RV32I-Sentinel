
`timescale 1ns/1ps

module tb_sentinel_bus_guard;

  reg         clk;
  reg         resetn;

  // CPU-facing signals
  reg         cpu_mem_valid;
  reg         cpu_mem_instr;
  wire        cpu_mem_ready;
  reg  [31:0] cpu_mem_addr;
  reg  [31:0] cpu_mem_wdata;
  reg  [3:0]  cpu_mem_wstrb;
  wire [31:0] cpu_mem_rdata;

  // Memory-facing signals
  wire        mem_valid;
  wire        mem_instr;
  reg         mem_ready;
  wire [31:0] mem_addr;
  wire [31:0] mem_wdata;
  wire [3:0]  mem_wstrb;
  reg  [31:0] mem_rdata;

  // Diagnostics
  wire        access_allowed;
  wire        violation;
  wire [3:0]  fault_reason;

  integer tests;
  integer errors;
  integer violation_count;

  // ------------------------------------------------
  // DUT
  // ------------------------------------------------
  sentinel_bus_guard dut (
    .clk            (clk),
    .resetn         (resetn),

    .cpu_mem_valid  (cpu_mem_valid),
    .cpu_mem_instr  (cpu_mem_instr),
    .cpu_mem_ready  (cpu_mem_ready),
    .cpu_mem_addr   (cpu_mem_addr),
    .cpu_mem_wdata  (cpu_mem_wdata),
    .cpu_mem_wstrb  (cpu_mem_wstrb),
    .cpu_mem_rdata  (cpu_mem_rdata),

    .mem_valid      (mem_valid),
    .mem_instr      (mem_instr),
    .mem_ready      (mem_ready),
    .mem_addr       (mem_addr),
    .mem_wdata      (mem_wdata),
    .mem_wstrb      (mem_wstrb),
    .mem_rdata      (mem_rdata),

    .access_allowed (access_allowed),
    .violation      (violation),
    .fault_reason   (fault_reason)
  );

  // ------------------------------------------------
  // Clock
  // ------------------------------------------------
  always #5 clk = ~clk;

  // ------------------------------------------------
  // Count violation events
  // ------------------------------------------------
  always @(posedge clk) begin
    if (resetn && violation)
      violation_count = violation_count + 1;
  end

  // ------------------------------------------------
  // General test task
  // ------------------------------------------------
  task check_state;
    input [8*80-1:0] test_name;
    input         expected_allowed;
    input         expected_violation;
    input         expected_mem_valid;
    input         expected_cpu_ready;
    input [31:0]  expected_cpu_rdata;
    input [3:0]   expected_reason;

    begin
      #1;

      tests = tests + 1;

      if ((access_allowed === expected_allowed) &&
          (violation      === expected_violation) &&
          (mem_valid      === expected_mem_valid) &&
          (cpu_mem_ready  === expected_cpu_ready) &&
          (cpu_mem_rdata  === expected_cpu_rdata) &&
          (fault_reason   === expected_reason)) begin

        $display("PASS: %0s", test_name);

      end
      else begin

        $display("FAIL: %0s", test_name);

        $display(
          "      allowed=%b violation=%b mem_valid=%b cpu_ready=%b rdata=%h reason=%h",
          access_allowed,
          violation,
          mem_valid,
          cpu_mem_ready,
          cpu_mem_rdata,
          fault_reason
        );

        $display(
          "      expected: allowed=%b violation=%b mem_valid=%b cpu_ready=%b rdata=%h reason=%h",
          expected_allowed,
          expected_violation,
          expected_mem_valid,
          expected_cpu_ready,
          expected_cpu_rdata,
          expected_reason
        );

        errors = errors + 1;
      end
    end
  endtask

  // ------------------------------------------------
  // Main test sequence
  // ------------------------------------------------
  initial begin

    clk             = 0;
    resetn          = 0;

    cpu_mem_valid   = 0;
    cpu_mem_instr   = 0;
    cpu_mem_addr    = 0;
    cpu_mem_wdata   = 0;
    cpu_mem_wstrb   = 0;

    mem_ready       = 1;
    mem_rdata       = 32'hDEADBEEF;

    tests           = 0;
    errors          = 0;
    violation_count = 0;

    repeat (3) @(posedge clk);

    @(negedge clk);
    resetn = 1;

    $display("--------------------------------");
    $display("SENTINEL BUS GUARD TESTS");
    $display("--------------------------------");

    // ============================================
    // TEST 1: Authorised ROM instruction fetch
    // ============================================
    @(negedge clk);

    cpu_mem_valid = 1;
    cpu_mem_instr = 1;
    cpu_mem_addr  = 32'h00000000;
    cpu_mem_wdata = 0;
    cpu_mem_wstrb = 0;

    mem_ready = 1;
    mem_rdata = 32'h00500093;

    check_state(
      "ROM fetch forwarded",
      1, 0, 1, 1,
      32'h00500093, 4'h0
    );

    if ((mem_addr  === 32'h00000000) &&
        (mem_instr === 1'b1))
      $display("PASS: ROM request fields forwarded.");
    else begin
      $display("FAIL: ROM request fields corrupted.");
      errors = errors + 1;
    end

    // ============================================
    // TEST 2: Authorised RAM write
    // ============================================
    @(negedge clk);
    
    mem_rdata = 32'hDEADBEEF;

    cpu_mem_instr = 0;
    cpu_mem_addr  = 32'h00001000;
    cpu_mem_wdata = 32'hAABBCCDD;
    cpu_mem_wstrb = 4'b1111;

    check_state(
      "RAM write forwarded",
      1, 0, 1, 1,
      32'hDEADBEEF, 4'h0
    );

    if ((mem_addr  === 32'h00001000) &&
        (mem_wdata === 32'hAABBCCDD) &&
        (mem_wstrb === 4'b1111))
      $display("PASS: RAM write fields forwarded.");
    else begin
      $display("FAIL: RAM write fields corrupted.");
      errors = errors + 1;
    end

    // ============================================
    // TEST 3: Allowed transaction waits for memory
    // ============================================
    @(negedge clk);

    cpu_mem_valid = 1;
    cpu_mem_addr  = 32'h00001004;
    cpu_mem_wstrb = 0;

    mem_ready = 0;

    check_state(
      "Allowed transaction waits for memory",
      1, 0, 1, 0,
      32'hDEADBEEF, 4'h0
    );

    @(negedge clk);
    mem_ready = 1;

    check_state(
      "Allowed transaction completes when memory is ready",
      1, 0, 1, 1,
      32'hDEADBEEF, 4'h0
    );

    // ============================================
    // TEST 4: ROM write denied
    // ============================================
    @(negedge clk);

    cpu_mem_addr  = 32'h00000004;
    cpu_mem_wdata = 32'hFFFFFFFF;
    cpu_mem_wstrb = 4'b1111;

    mem_ready = 0;

    check_state(
      "ROM write suppressed and locally acknowledged",
      0, 1, 0, 1,
      32'h00000000, 4'h1
    );

    // ============================================
    // TEST 5: Protected RAM write denied
    // ============================================
    @(negedge clk);

    cpu_mem_addr  = 32'h00002000;
    cpu_mem_wdata = 32'h12345678;
    cpu_mem_wstrb = 4'b1111;

    check_state(
      "Protected write suppressed",
      0, 1, 0, 1,
      32'h00000000, 4'h1
    );

    // ============================================
    // TEST 6: Equipment read denied
    // ============================================
    @(negedge clk);

    cpu_mem_addr  = 32'hFFFF0004;
    cpu_mem_wstrb = 4'b0000;

    check_state(
      "Equipment read suppressed",
      0, 1, 0, 1,
      32'h00000000, 4'h2
    );

    // ============================================
    // TEST 7: Unmapped access denied
    // ============================================
    @(negedge clk);

    cpu_mem_addr  = 32'hFFFF0040;
    cpu_mem_wstrb = 4'b0000;

    check_state(
      "Unmapped read suppressed",
      0, 1, 0, 1,
      32'h00000000, 4'h4
    );

    // ============================================
    // TEST 8: Held denied transaction
    // ============================================
    @(negedge clk);

    cpu_mem_addr  = 32'h00002000;
    cpu_mem_wdata = 32'hCAFEBABE;
    cpu_mem_wstrb = 4'b1111;
    cpu_mem_valid = 1;

    check_state(
      "First denied event generated",
      0, 1, 0, 1,
      32'h00000000, 4'h1
    );

    @(posedge clk);
    #1;

    check_state(
      "Held denied request does not repeat event",
      0, 0, 0, 1,
      32'h00000000, 4'h1
    );

    repeat (3) begin
      @(posedge clk);
      #1;

      if (violation !== 1'b0) begin
        $display("FAIL: Repeated violation event.");
        errors = errors + 1;
      end
    end

    // Four earlier denied transactions have already
    // generated four events. This held transaction
    // generates the fifth event.
    if (violation_count == 5)
      $display("PASS: Held transaction counted once.");
    else begin
      $display(
        "FAIL: Held transaction event count = %0d",
        violation_count
      );
      errors = errors + 1;
    end

    // ============================================
    // TEST 9: Changed transaction while valid
    // ============================================
    @(negedge clk);

    cpu_mem_addr  = 32'h00000008;
    cpu_mem_wdata = 32'h11223344;
    cpu_mem_wstrb = 4'b1111;

    check_state(
      "Changed denied transaction generates new event",
      0, 1, 0, 1,
      32'h00000000, 4'h1
    );

    @(posedge clk);
    #1;

    check_state(
      "Second held request event suppressed",
      0, 0, 0, 1,
      32'h00000000, 4'h1
    );

    // The changed transaction generates event six.
    if (violation_count == 6)
      $display("PASS: Distinct denied transactions counted separately.");
    else begin
      $display(
        "FAIL: Distinct transaction count = %0d",
        violation_count
      );
      errors = errors + 1;
    end

    // ============================================
    // TEST 10: Same request after bus release
    // ============================================
    @(negedge clk);

    cpu_mem_valid = 0;

    @(posedge clk);
    #1;

    @(negedge clk);

    cpu_mem_valid = 1;
    cpu_mem_addr  = 32'h00000008;
    cpu_mem_wdata = 32'h11223344;
    cpu_mem_wstrb = 4'b1111;

    check_state(
        "Released and repeated request generates new event",
        0, 1, 0, 1,
        32'h00000000, 4'h1
    );

    // Allow the next rising edge to register event seven.
    @(posedge clk);
    #1;

	if (violation_count == 7)
	  $display("PASS: Repeated request after release counted again.");
	else begin
	  $display(
		"FAIL: Repeated request count = %0d",
		violation_count
	  );
	  errors = errors + 1;
	end

    // ============================================
    // TEST 11: Idle bus
    // ============================================
    @(negedge clk);

    cpu_mem_valid = 0;
    cpu_mem_instr = 0;
    cpu_mem_addr  = 32'h00003000;
    cpu_mem_wstrb = 4'b1111;

    check_state(
      "Idle bus does not generate violation",
      0, 0, 0, 0,
      32'h00000000, 4'h0
    );

    // ============================================
    // Final result
    // ============================================
    $display("--------------------------------");
    $display("Tests executed:   %0d", tests);
    $display("Errors:           %0d", errors);
    $display("Violation events: %0d", violation_count);

    if (errors == 0)
      $display("ALL BUS GUARD TESTS PASSED.");
    else
      $display("BUS GUARD TESTS FAILED.");

    $display("--------------------------------");

    $finish;
  end

  // Global timeout
  initial begin
    #1000000;
    $display("FAIL: Bus guard simulation timeout.");
    $finish;
  end

endmodule
