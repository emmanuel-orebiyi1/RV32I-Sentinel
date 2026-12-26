
`timescale 1ns/1ps

module tb_equipment_controller;

    reg clk;
    reg resetn;
    reg control_write;
    reg [31:0] control_wdata;

    wire equipment_state;
    wire equipment_led;

    integer errors;

    equipment_controller dut (
        .clk(clk),
        .resetn(resetn),
        .control_write(control_write),
        .control_wdata(control_wdata),
        .equipment_state(equipment_state),
        .equipment_led(equipment_led)
    );

    always #5 clk = ~clk;

    initial begin
        clk = 0;
        resetn = 0;
        control_write = 0;
        control_wdata = 0;
        errors = 0;

        // Test 1: Reset should switch equipment OFF
        #12;
        if (equipment_state === 0 && equipment_led === 0)
            $display("PASS: Equipment reset to OFF.");
        else begin
            $display("FAIL: Equipment did not reset.");
            errors = errors + 1;
        end

        resetn = 1;

        // Test 2: Write 1 to activate equipment
        @(negedge clk);
        control_wdata = 32'h00000001;
        control_write = 1;

        @(posedge clk);
        #1;
        if (equipment_state === 1 && equipment_led === 1)
            $display("PASS: Equipment activated.");
        else begin
            $display("FAIL: Equipment activation failed.");
            errors = errors + 1;
        end

        // Test 3: No write should preserve current state
        @(negedge clk);
        control_write = 0;
        control_wdata = 32'h00000000;

        @(posedge clk);
        #1;
        if (equipment_state === 1)
            $display("PASS: Equipment state held without write.");
        else begin
            $display("FAIL: Equipment state changed unexpectedly.");
            errors = errors + 1;
        end

        // Test 4: Write 0 to deactivate equipment
        @(negedge clk);
        control_write = 1;
        control_wdata = 32'h00000000;

        @(posedge clk);
        #1;
        if (equipment_state === 0 && equipment_led === 0)
            $display("PASS: Equipment deactivated.");
        else begin
            $display("FAIL: Equipment deactivation failed.");
            errors = errors + 1;
        end

        // Test 5: Ignore writes while reset is asserted
        @(negedge clk);
        resetn = 0;
        control_wdata = 32'h00000001;
        control_write = 1;

        #1;
        if (equipment_state === 0)
            $display("PASS: Reset overrides equipment writes.");
        else begin
            $display("FAIL: Reset behaviour incorrect.");
            errors = errors + 1;
        end

        $display("--------------------------------");
        if (errors == 0)
            $display("ALL EQUIPMENT TESTS PASSED.");
        else
            $display("EQUIPMENT TESTS FAILED: %0d error(s).", errors);
        $display("--------------------------------");

        $finish;
    end

endmodule
