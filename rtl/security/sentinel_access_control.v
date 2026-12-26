
`timescale 1ns/1ps

module sentinel_access_control (

    input wire        mem_valid,
    input wire        mem_instr,
    input wire [31:0] mem_addr,
    input wire [3:0]  mem_wstrb,

    output reg        access_allowed,
    output reg        violation,
    output reg [3:0]  fault_reason

);

    // ------------------------------------------------
    // Fault reason codes
    // ------------------------------------------------

    localparam [3:0]
        REASON_NONE                 = 4'b0000,
        REASON_WRITE_READ_ONLY      = 4'b0001,
        REASON_READ_WRITE_ONLY      = 4'b0010,
        REASON_FETCH_NON_EXECUTABLE = 4'b0011,
        REASON_UNMAPPED_ADDRESS     = 4'b0100,
        REASON_INVALID_ACCESS_TYPE  = 4'b0101;

    // ------------------------------------------------
    // Access classification
    // ------------------------------------------------

    wire is_read;
    wire is_write;

    assign is_read  = (mem_wstrb == 4'b0000);
    assign is_write = (mem_wstrb != 4'b0000);

    // ------------------------------------------------
    // Combinational access-control policy
    // ------------------------------------------------

    always @(*) begin

        access_allowed = 1'b0;
        violation      = 1'b0;
        fault_reason   = REASON_NONE;

        if (mem_valid) begin

            // Instruction fetches cannot be writes.
            if (mem_instr && is_write) begin

                violation    = 1'b1;
                fault_reason = REASON_INVALID_ACCESS_TYPE;

            end

            // ----------------------------------------
            // Firmware ROM: 0x00000000 - 0x00000FFF
            // Read-only and executable.
            // ----------------------------------------

            else if (mem_addr <= 32'h00000FFF) begin

                if (mem_instr || is_read)
                    access_allowed = 1'b1;
                else begin
                    violation    = 1'b1;
                    fault_reason = REASON_WRITE_READ_ONLY;
                end

            end

            // ----------------------------------------
            // Operational RAM: 0x00001000 - 0x00001FFF
            // Read/write, data-only.
            // ----------------------------------------

            else if (
                (mem_addr >= 32'h00001000) &&
                (mem_addr <= 32'h00001FFF)
            ) begin

                if (mem_instr) begin
                    violation    = 1'b1;
                    fault_reason = REASON_FETCH_NON_EXECUTABLE;
                end
                else begin
                    access_allowed = 1'b1;
                end

            end

            // ----------------------------------------
            // Protected configuration: 0x00002000 - 0x000020FF
            // Read-only, data-only.
            // ----------------------------------------

            else if (
                (mem_addr >= 32'h00002000) &&
                (mem_addr <= 32'h000020FF)
            ) begin

                if (mem_instr) begin
                    violation    = 1'b1;
                    fault_reason = REASON_FETCH_NON_EXECUTABLE;
                end
                else if (is_write) begin
                    violation    = 1'b1;
                    fault_reason = REASON_WRITE_READ_ONLY;
                end
                else begin
                    access_allowed = 1'b1;
                end

            end

            // ----------------------------------------
            // Sensor input: 0xFFFF0000 - 0xFFFF0003
            // Read-only, data-only.
            // ----------------------------------------

            else if (
                (mem_addr >= 32'hFFFF0000) &&
                (mem_addr <= 32'hFFFF0003)
            ) begin

                if (mem_instr) begin
                    violation    = 1'b1;
                    fault_reason = REASON_FETCH_NON_EXECUTABLE;
                end
                else if (is_write) begin
                    violation    = 1'b1;
                    fault_reason = REASON_WRITE_READ_ONLY;
                end
                else begin
                    access_allowed = 1'b1;
                end

            end

            // ----------------------------------------
            // Equipment control: 0xFFFF0004 - 0xFFFF0007
            // Write-only, data-only.
            // ----------------------------------------

            else if (
                (mem_addr >= 32'hFFFF0004) &&
                (mem_addr <= 32'hFFFF0007)
            ) begin

                if (mem_instr) begin
                    violation    = 1'b1;
                    fault_reason = REASON_FETCH_NON_EXECUTABLE;
                end
                else if (is_read) begin
                    violation    = 1'b1;
                    fault_reason = REASON_READ_WRITE_ONLY;
                end
                else begin
                    access_allowed = 1'b1;
                end

            end

            // ----------------------------------------
            // Existing read-only diagnostic registers
            // ----------------------------------------

            else if (
                (mem_addr == 32'hFFFF0010) ||
                (mem_addr == 32'hFFFF0014) ||
                (mem_addr == 32'hFFFF0018) ||
                (mem_addr == 32'hFFFF001C)
            ) begin

                if (mem_instr) begin
                    violation    = 1'b1;
                    fault_reason = REASON_FETCH_NON_EXECUTABLE;
                end
                else if (is_write) begin
                    violation    = 1'b1;
                    fault_reason = REASON_WRITE_READ_ONLY;
                end
                else begin
                    access_allowed = 1'b1;
                end

            end

            // ----------------------------------------
            // Existing mailbox read-only registers
            // ----------------------------------------

            else if (
                (mem_addr == 32'hFFFF0020) ||
                (mem_addr == 32'hFFFF0024) ||
                (mem_addr == 32'hFFFF0028) ||
                (mem_addr == 32'hFFFF002C) ||
                (mem_addr == 32'hFFFF0030)
            ) begin

                if (mem_instr) begin
                    violation    = 1'b1;
                    fault_reason = REASON_FETCH_NON_EXECUTABLE;
                end
                else if (is_write) begin
                    violation    = 1'b1;
                    fault_reason = REASON_WRITE_READ_ONLY;
                end
                else begin
                    access_allowed = 1'b1;
                end

            end

            // ----------------------------------------
            // Mailbox acknowledgement: 0xFFFF0034
            // Write-only.
            // ----------------------------------------

            else if (mem_addr == 32'hFFFF0034) begin

                if (mem_instr) begin
                    violation    = 1'b1;
                    fault_reason = REASON_FETCH_NON_EXECUTABLE;
                end
                else if (is_read) begin
                    violation    = 1'b1;
                    fault_reason = REASON_READ_WRITE_ONLY;
                end
                else begin
                    access_allowed = 1'b1;
                end

            end

            // ----------------------------------------
            // Trace status: 0xFFFF0038
            // Read-only.
            // ----------------------------------------

            else if (mem_addr == 32'hFFFF0038) begin

                if (mem_instr) begin
                    violation    = 1'b1;
                    fault_reason = REASON_FETCH_NON_EXECUTABLE;
                end
                else if (is_write) begin
                    violation    = 1'b1;
                    fault_reason = REASON_WRITE_READ_ONLY;
                end
                else begin
                    access_allowed = 1'b1;
                end

            end

            // ----------------------------------------
            // Trace read index: 0xFFFF003C
            // Write-only.
            // ----------------------------------------

            else if (mem_addr == 32'hFFFF003C) begin

                if (mem_instr) begin
                    violation    = 1'b1;
                    fault_reason = REASON_FETCH_NON_EXECUTABLE;
                end
                else if (is_read) begin
                    violation    = 1'b1;
                    fault_reason = REASON_READ_WRITE_ONLY;
                end
                else begin
                    access_allowed = 1'b1;
                end

            end

            // ----------------------------------------
            // Selected trace event: 0xFFFF0040
            // Read-only.
            // ----------------------------------------

            else if (mem_addr == 32'hFFFF0040) begin

                if (mem_instr) begin
                    violation    = 1'b1;
                    fault_reason = REASON_FETCH_NON_EXECUTABLE;
                end
                else if (is_write) begin
                    violation    = 1'b1;
                    fault_reason = REASON_WRITE_READ_ONLY;
                end
                else begin
                    access_allowed = 1'b1;
                end

            end

            // ----------------------------------------
            // Unmapped addresses: deny all.
            // ----------------------------------------

            else begin

                violation    = 1'b1;
                fault_reason = REASON_UNMAPPED_ADDRESS;

            end

        end

    end

endmodule
