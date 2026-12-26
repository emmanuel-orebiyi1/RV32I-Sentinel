
`timescale 1ns/1ps

module tb_invalid_access_type;

    reg        mem_valid;
    reg        mem_instr;
    reg [31:0] mem_addr;
    reg [3:0]  mem_wstrb;

    wire       access_allowed;
    wire       violation;
    wire [3:0] fault_reason;

    integer errors;
    integer tests;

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
    // Test task
    // ------------------------------------------------

    task check_result;
        input expected_allowed;
        input expected_violation;
        input [3:0] expected_reason;
        input [255:0] test_name;

        begin
            #5;
            tests = tests + 1;

            if ((access_allowed === expected_allowed) &&
                (violation === expected_violation) &&
                (fault_reason === expected_reason)) begin

                $display("PASS: %0s", test_name);

            end else begin

                $display("FAIL: %0s", test_name);
                $display("      allowed=%b expected=%b",
                         access_allowed, expected_allowed);
                $display("      violation=%b expected=%b",
                         violation, expected_violation);
                $display("      reason=%d expected=%d",
                         fault_reason, expected_reason);

                errors = errors + 1;
            end
        end
    endtask

    // ------------------------------------------------
    // Test sequence
    // ------------------------------------------------

    initial begin

        errors = 0;
        tests = 0;

        mem_valid = 0;
        mem_instr = 0;
        mem_addr  = 0;
        mem_wstrb = 0;

        #10;

        $display("----------------------------------------");
        $display("PHASE 6.8: INVALID ACCESS TYPE");
        $display("----------------------------------------");

        // Test 1: Instruction fetch with full-word write strobes.
        mem_valid = 1;
        mem_instr = 1;
        mem_addr  = 32'h00000000;
        mem_wstrb = 4'b1111;

        check_result(0, 1, 4'd5,
                     "Full-word instruction fetch write denied");

        // Test 2: Instruction fetch with byte write strobe.
        mem_valid = 1;
        mem_instr = 1;
        mem_addr  = 32'h00000000;
        mem_wstrb = 4'b0001;

        check_result(0, 1, 4'd5,
                     "Byte instruction fetch write denied");

        // Test 3: Instruction fetch with halfword write strobes.
        mem_valid = 1;
        mem_instr = 1;
        mem_addr  = 32'h00000000;
        mem_wstrb = 4'b0011;

        check_result(0, 1, 4'd5,
                     "Halfword instruction fetch write denied");

        // Test 4: Valid instruction fetch from ROM.
        mem_valid = 1;
        mem_instr = 1;
        mem_addr  = 32'h00000000;
        mem_wstrb = 4'b0000;

        check_result(1, 0, 4'd0,
                     "Valid ROM instruction fetch allowed");

        // Test 5: Valid data write to operational RAM.
        mem_valid = 1;
        mem_instr = 0;
        mem_addr  = 32'h00001000;
        mem_wstrb = 4'b1111;

        check_result(1, 0, 4'd0,
                     "Valid operational RAM write allowed");

        // Test 6: Invalid access while request is inactive.
        mem_valid = 0;
        mem_instr = 1;
        mem_addr  = 32'h00000000;
        mem_wstrb = 4'b1111;

        check_result(0, 0, 4'd0,
                     "Inactive request produces no violation");

        // ------------------------------------------------
        // Summary
        // ------------------------------------------------

        $display("----------------------------------------");
        $display("Tests executed: %0d", tests);
        $display("Errors:         %0d", errors);

        if (errors == 0)
            $display("PHASE 6.8 PASSED");
        else
            $display("PHASE 6.8 FAILED: %0d error(s)", errors);

        $display("----------------------------------------");

        $finish;
    end

endmodule
