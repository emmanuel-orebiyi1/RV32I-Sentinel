
`timescale 1ns/1ps

module tb_sentinel_rom_diagnostic;

    // 50 MHz clock: 20 ns period
    reg clk = 0;
    reg resetn = 0;

    reg [7:0] sensor_switches = 8'b0;
    reg uart_rx = 1'b1;

    wire protocol_error;
    wire uart_framing_error;

    wire access_allowed;
    wire violation;
    wire [3:0] fault_reason;

    wire equipment_led;

    wire [6:0] HEX0, HEX1, HEX2, HEX3;

    wire trace_valid;
    wire [35:0] trace_data;
    wire trap;

    integer fetch_count = 0;
    integer cycle_count = 0;
    reg trap_reported = 0;

    // Clock generation
    always #10 clk = ~clk;

    // Device under test
    rv32i_sentinel_system #(
        .CLK_FREQ(50000000),
        .BAUD_RATE(115200)
    ) dut (
        .clk(clk),
        .resetn(resetn),

        .sensor_switches(sensor_switches),
        .uart_rx(uart_rx),

        .protocol_error(protocol_error),
        .uart_framing_error(uart_framing_error),

        .access_allowed(access_allowed),
        .violation(violation),
        .fault_reason(fault_reason),

        .equipment_led(equipment_led),

        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3),

        .trace_valid(trace_valid),
        .trace_data(trace_data),

        .trap(trap)
    );

    // Reset sequence
    initial begin
        $display("------------------------------------------");
        $display(" RV32I-Sentinel ROM Diagnostic");
        $display("------------------------------------------");

        $display("Firmware expected: 0000006F");

        #200;
        resetn = 1'b1;

        $display("[%0t] Reset released", $time);

        #10000;

        $display("------------------------------------------");
        $display(" Diagnostic Summary");
        $display("------------------------------------------");
        $display("Instruction responses: %0d", fetch_count);
        $display("Final trap: %b", trap);
        $display("Final equipment LED: %b", equipment_led);
        $display("Access violation: %b", violation);
        $display("Fault reason: %h", fault_reason);

        $finish;
    end

    // Observe CPU memory transactions
    always @(posedge clk) begin
        if (!resetn) begin
            cycle_count <= 0;
        end else begin
            cycle_count <= cycle_count + 1;

            if (dut.cpu_mem_valid && dut.cpu_mem_ready) begin
                fetch_count <= fetch_count + 1;

                $display(
                    "[%0t] TRANSACTION: valid=%b instr=%b addr=%h data=%h ready=%b",
                    $time,
                    dut.cpu_mem_valid,
                    dut.cpu_mem_instr,
                    dut.cpu_mem_addr,
                    dut.cpu_mem_rdata,
                    dut.cpu_mem_ready
                );
            end

            if (trap && !trap_reported) begin
                trap_reported <= 1'b1;

                $display(
                    "[%0t] *** CPU TRAP ASSERTED ***",
                    $time
                );

                $display(
                    "Current CPU address: %h",
                    dut.cpu_mem_addr
                );

                $display(
                    "Current memory data: %h",
                    dut.cpu_mem_rdata
                );
            end
        end
    end

endmodule
