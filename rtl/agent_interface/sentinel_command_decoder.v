
`timescale 1ns/1ps

module sentinel_command_decoder (
    input wire clk,
    input wire resetn,

    // Byte stream from UART receiver
    input wire [7:0] byte_data,
    input wire byte_valid,
    input wire uart_framing_error,

    // Handshake with command mailbox
    input wire cmd_ready,
    output reg cmd_valid,

    output reg [7:0] cmd_id,
    output reg [7:0] resource_id,
    output reg [1:0] operation,
    output reg [31:0] command_value,

    // One-cycle pulse for an invalid frame
    output reg protocol_error
);

    localparam [3:0]
        WAIT_SYNC = 4'd0,
        GET_ID    = 4'd1,
        GET_RESOURCE = 4'd2,
        GET_OPERATION = 4'd3,
        GET_VALUE0 = 4'd4,
        GET_VALUE1 = 4'd5,
        GET_VALUE2 = 4'd6,
        GET_VALUE3 = 4'd7,
        GET_CHECKSUM = 4'd8,
        HOLD_COMMAND = 4'd9;

    localparam [7:0] SYNC_BYTE = 8'hA5;

    reg [3:0] state;
    reg [7:0] checksum;

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            state          <= WAIT_SYNC;
            checksum       <= 8'd0;

            cmd_valid      <= 1'b0;
            cmd_id         <= 8'd0;
            resource_id    <= 8'd0;
            operation      <= 2'd0;
            command_value  <= 32'd0;

            protocol_error <= 1'b0;
        end
        else begin
            protocol_error <= 1'b0;

            // An invalid UART stop bit invalidates any partial frame.
            if (uart_framing_error && state != HOLD_COMMAND) begin
                state <= WAIT_SYNC;
                checksum <= 8'd0;
                protocol_error <= 1'b1;
            end

            else begin
                case (state)

                    WAIT_SYNC: begin
                        if (byte_valid && byte_data == SYNC_BYTE) begin
                            checksum <= 8'd0;
                            state <= GET_ID;
                        end
                    end

                    GET_ID: begin
                        if (byte_valid) begin
                            cmd_id <= byte_data;
                            checksum <= checksum ^ byte_data;
                            state <= GET_RESOURCE;
                        end
                    end

                    GET_RESOURCE: begin
                        if (byte_valid) begin
                            resource_id <= byte_data;
                            checksum <= checksum ^ byte_data;
                            state <= GET_OPERATION;
                        end
                    end

                    GET_OPERATION: begin
                        if (byte_valid) begin
                            if (byte_data[7:2] != 6'b0) begin
                                state <= WAIT_SYNC;
                                checksum <= 8'd0;
                                protocol_error <= 1'b1;
                            end
                            else begin
                                operation <= byte_data[1:0];
                                checksum <= checksum ^ byte_data;
                                state <= GET_VALUE0;
                            end
                        end
                    end

                    GET_VALUE0: begin
                        if (byte_valid) begin
                            command_value[7:0] <= byte_data;
                            checksum <= checksum ^ byte_data;
                            state <= GET_VALUE1;
                        end
                    end

                    GET_VALUE1: begin
                        if (byte_valid) begin
                            command_value[15:8] <= byte_data;
                            checksum <= checksum ^ byte_data;
                            state <= GET_VALUE2;
                        end
                    end

                    GET_VALUE2: begin
                        if (byte_valid) begin
                            command_value[23:16] <= byte_data;
                            checksum <= checksum ^ byte_data;
                            state <= GET_VALUE3;
                        end
                    end

                    GET_VALUE3: begin
                        if (byte_valid) begin
                            command_value[31:24] <= byte_data;
                            checksum <= checksum ^ byte_data;
                            state <= GET_CHECKSUM;
                        end
                    end

                    GET_CHECKSUM: begin
                        if (byte_valid) begin
                            if (byte_data == checksum) begin
                                cmd_valid <= 1'b1;
                                state <= HOLD_COMMAND;
                            end
                            else begin
                                state <= WAIT_SYNC;
                                checksum <= 8'd0;
                                protocol_error <= 1'b1;
                            end
                        end
                    end

                    HOLD_COMMAND: begin
                        // Keep command fields stable until accepted.
                        if (cmd_ready) begin
                            cmd_valid <= 1'b0;
                            checksum <= 8'd0;
                            state <= WAIT_SYNC;
                        end
                    end

                    default: begin
                        state <= WAIT_SYNC;
                        cmd_valid <= 1'b0;
                        checksum <= 8'd0;
                    end

                endcase
            end
        end
    end

endmodule
