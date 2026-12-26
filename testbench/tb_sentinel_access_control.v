`timescale 1ns/1ps

module tb_sentinel_access_control;

  reg         mem_valid;
  reg         mem_instr;
  reg  [31:0] mem_addr;
  reg  [3:0]  mem_wstrb;

  wire        access_allowed;
  wire        violation;
  wire [3:0]  fault_reason;

  integer tests;
  integer errors;

  // ------------------------------------------------
  // DUT
  // ------------------------------------------------
  sentinel_access_control dut (
    .mem_valid      (mem_valid),
    .mem_instr      (mem_instr),
    .mem_addr       (mem_addr),
    .mem_wstrb      (mem_wstrb),

    .access_allowed (access_allowed),
    .violation      (violation),
    .fault_reason   (fault_reason)
  );

  // ------------------------------------------------
  // Access-policy test task
  // ------------------------------------------------
  task check_access;
    input [255:0] test_name;
    input         valid;
    input         instr;
    input [31:0]  address;
    input [3:0]   strobes;
    input         expected_allowed;
    input         expected_violation;
    input [3:0]   expected_reason;

    begin
      mem_valid = valid;
      mem_instr = instr;
      mem_addr  = address;
      mem_wstrb = strobes;

      #1;

      tests = tests + 1;

      if ((access_allowed === expected_allowed) &&
          (violation      === expected_violation) &&
          (fault_reason   === expected_reason)) begin
        $display(
          "PASS: %0s",
          test_name
        );
      end
      else begin
        $display(
          "FAIL: %0s | allowed=%b violation=%b reason=%h",
          test_name,
          access_allowed,
          violation,
          fault_reason
        );

        $display(
          "      Expected: allowed=%b violation=%b reason=%h",
          expected_allowed,
          expected_violation,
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
    mem_valid = 0;
    mem_instr = 0;
    mem_addr  = 0;
    mem_wstrb = 0;

    tests     = 0;
    errors    = 0;

    $display("--------------------------------");
    $display("SENTINEL ACCESS CONTROL TESTS");
    $display("--------------------------------");

    // ============================================
    // TEST GROUP 1: Firmware ROM
    // ============================================
    check_access(
      "ROM instruction fetch",
      1, 1, 32'h00000000, 4'b0000,
      1, 0, 4'h0
    );

    check_access(
      "ROM data read",
      1, 0, 32'h00000004, 4'b0000,
      1, 0, 4'h0
    );

    check_access(
      "ROM write denied",
      1, 0, 32'h00000004, 4'b1111,
      0, 1, 4'h1
    );

    check_access(
      "ROM upper boundary fetch",
      1, 1, 32'h00000FFC, 4'b0000,
      1, 0, 4'h0
    );

    // ============================================
    // TEST GROUP 2: Operational RAM
    // ============================================
    check_access(
      "RAM data read",
      1, 0, 32'h00001000, 4'b0000,
      1, 0, 4'h0
    );

    check_access(
      "RAM full-word write",
      1, 0, 32'h00001000, 4'b1111,
      1, 0, 4'h0
    );

    check_access(
      "RAM byte write",
      1, 0, 32'h00001004, 4'b0001,
      1, 0, 4'h0
    );

    check_access(
      "RAM instruction fetch denied",
      1, 1, 32'h00001000, 4'b0000,
      0, 1, 4'h3
    );

    // ============================================
    // TEST GROUP 3: Protected configuration
    // ============================================
    check_access(
      "Protected RAM read",
      1, 0, 32'h00002000, 4'b0000,
      1, 0, 4'h0
    );

    check_access(
      "Protected RAM write denied",
      1, 0, 32'h00002000, 4'b1111,
      0, 1, 4'h1
    );

    check_access(
      "Protected RAM fetch denied",
      1, 1, 32'h00002000, 4'b0000,
      0, 1, 4'h3
    );

    check_access(
      "Protected RAM upper boundary read",
      1, 0, 32'h000020FC, 4'b0000,
      1, 0, 4'h0
    );

    // ============================================
    // TEST GROUP 4: Sensor input
    // ============================================
    check_access(
      "Sensor read",
      1, 0, 32'hFFFF0000, 4'b0000,
      1, 0, 4'h0
    );

    check_access(
      "Sensor write denied",
      1, 0, 32'hFFFF0000, 4'b0001,
      0, 1, 4'h1
    );

    check_access(
      "Sensor instruction fetch denied",
      1, 1, 32'hFFFF0000, 4'b0000,
      0, 1, 4'h3
    );

    // ============================================
    // TEST GROUP 5: Equipment control
    // ============================================
    check_access(
      "Equipment write",
      1, 0, 32'hFFFF0004, 4'b0001,
      1, 0, 4'h0
    );

    check_access(
      "Equipment read denied",
      1, 0, 32'hFFFF0004, 4'b0000,
      0, 1, 4'h2
    );

    check_access(
      "Equipment instruction fetch denied",
      1, 1, 32'hFFFF0004, 4'b0000,
      0, 1, 4'h3
    );

    // ============================================
    // TEST GROUP 6: Sentinel registers
    // ============================================
    check_access(
      "Sentinel status read",
      1, 0, 32'hFFFF0010, 4'b0000,
      1, 0, 4'h0
    );

    check_access(
      "Fault address read",
      1, 0, 32'hFFFF0014, 4'b0000,
      1, 0, 4'h0
    );

    check_access(
      "Violation counter read",
      1, 0, 32'hFFFF001C, 4'b0000,
      1, 0, 4'h0
    );

    check_access(
      "Sentinel status write denied",
      1, 0, 32'hFFFF0010, 4'b1111,
      0, 1, 4'h1
    );

    // ============================================
    // TEST GROUP 7: Agent mailbox
    // ============================================
    check_access(
      "Agent status read",
      1, 0, 32'hFFFF0020, 4'b0000,
      1, 0, 4'h0
    );

    check_access(
      "Agent command ID read",
      1, 0, 32'hFFFF0024, 4'b0000,
      1, 0, 4'h0
    );

    check_access(
      "Agent command value read",
      1, 0, 32'hFFFF0030, 4'b0000,
      1, 0, 4'h0
    );

    check_access(
      "Agent mailbox write denied",
      1, 0, 32'hFFFF0024, 4'b1111,
      0, 1, 4'h1
    );

    check_access(
      "Agent acknowledgement write",
      1, 0, 32'hFFFF0034, 4'b0001,
      1, 0, 4'h0
    );

    check_access(
      "Agent acknowledgement read denied",
      1, 0, 32'hFFFF0034, 4'b0000,
      0, 1, 4'h2
    );

    // ============================================
    // TEST GROUP 8: Unmapped and invalid accesses
    // ============================================
    check_access(
      "Unmapped low address",
      1, 0, 32'h00003000, 4'b0000,
      0, 1, 4'h4
    );

    check_access(
      "Unmapped peripheral address",
      1, 0, 32'hFFFF0050, 4'b0001,
      0, 1, 4'h4
    );

    check_access(
      "Instruction fetch with write strobes",
      1, 1, 32'h00000000, 4'b1111,
      0, 1, 4'h5
    );

    // ============================================
    // TEST GROUP 9: Idle bus
    // ============================================
    check_access(
      "Idle bus produces no violation",
      0, 0, 32'h00003000, 4'b1111,
      0, 0, 4'h0
    );

    // ============================================
    // Final result
    // ============================================
    $display("--------------------------------");
    $display("Tests executed: %0d", tests);
    $display("Errors:         %0d", errors);

    if (errors == 0)
      $display("ALL ACCESS CONTROL TESTS PASSED.");
    else
      $display("ACCESS CONTROL TESTS FAILED.");

    $display("--------------------------------");

    $finish;
  end

endmodule