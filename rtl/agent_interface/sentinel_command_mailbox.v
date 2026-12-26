
`timescale 1ns/1ps

module sentinel_command_mailbox (

    input wire clk,
    input wire resetn,

    // Incoming command interface
    input wire cmd_valid,
    output wire cmd_ready,

    input wire [7:0] cmd_id,
    input wire [7:0] resource_id,
    input wire [1:0] operation,
    input wire [31:0] command_value,

    // CPU acknowledgement
    input wire cpu_ack,

    // CPU-visible mailbox registers
    output wire [31:0] status,
    output reg [7:0] command_id,
    output reg [7:0] command_resource,
    output reg [1:0] command_operation,
    output reg [31:0] command_value_out

);

    reg pending;

    // A new command can be accepted when the mailbox
    // is empty or when the current command is acknowledged.
    assign cmd_ready = !pending || cpu_ack;

    // Status register
    assign status = {
        30'b0,
        !pending,
        pending
    };

    always @(posedge clk or negedge resetn) begin

        if (!resetn) begin

            pending <= 1'b0;

            command_id <= 8'b0;
            command_resource <= 8'b0;
            command_operation <= 2'b0;
            command_value_out <= 32'b0;

        end

        else begin

            // Acknowledge the existing command.
            if (cpu_ack)
                pending <= 1'b0;

            // Capture a new command.
            // This also permits simultaneous acknowledgement
            // of the previous command and acceptance of a new one.
            if (cmd_valid && cmd_ready) begin

                command_id <= cmd_id;
                command_resource <= resource_id;
                command_operation <= operation;
                command_value_out <= command_value;

                pending <= 1'b1;

            end

        end

    end

endmodule
