
`timescale 1ns/1ps

module sentinel_memory (
    input  wire        clk,
    input  wire        resetn,

    // PicoRV32 guarded memory interface
    input  wire        mem_valid,
    input  wire        mem_instr,
    output wire        mem_ready,
    input  wire [31:0] mem_addr,
    input  wire [31:0] mem_wdata,
    input  wire [3:0]  mem_wstrb,
    output reg  [31:0] mem_rdata,

    // External agent-command interface
    input  wire        cmd_valid,
    output wire        cmd_ready,
    input  wire [7:0]  cmd_id,
    input  wire [7:0]  resource_id,
    input  wire [1:0]  operation,
    input  wire [31:0] command_value,

    // Physical sensor input
    input  wire [7:0] sensor_switches,

    // Security monitor inputs
    input  wire        monitor_violation,
    input  wire [31:0] monitor_fault_addr,
    input  wire [3:0]  monitor_fault_reason,
    input  wire        monitor_mem_instr,
    input  wire [3:0]  monitor_mem_wstrb,

    // Processor trace inputs
    input  wire        trace_valid,
    input  wire [35:0] trace_data,

    // Physical outputs
    output wire        equipment_led,
    output wire [6:0]  HEX0,
    output wire [6:0]  HEX1,
    output wire [6:0]  HEX2,
    output wire [6:0]  HEX3
);

    // =================================================
    // TRANSACTION CONTROLLER
    // =================================================

    localparam [1:0] STATE_IDLE     = 2'b00;
    localparam [1:0] STATE_WAIT     = 2'b01;
    localparam [1:0] STATE_RESPONSE = 2'b10;

    reg [1:0] state;

    reg [31:0] request_addr;
    reg        request_instr;

    reg        request_rom;
    reg        request_ram;
    reg        request_protected;

    reg [31:0] peripheral_read_data;

    // The CPU receives acknowledgement only in RESPONSE.
    assign mem_ready = (state == STATE_RESPONSE) && mem_valid;

    // =================================================
    // ADDRESS DECODING
    // =================================================

    wire rom_sel;
    wire ram_sel;
    wire protected_sel;
    wire sensor_sel;

    assign rom_sel =
        (mem_addr <= 32'h00000FFF);

    assign ram_sel =
        (mem_addr >= 32'h00001000) &&
        (mem_addr <= 32'h00001FFF);

    assign protected_sel =
        (mem_addr >= 32'h00002000) &&
        (mem_addr <= 32'h000020FF);

    assign sensor_sel =
        (mem_addr >= 32'hFFFF0000) &&
        (mem_addr <= 32'hFFFF0003);

    // =================================================
    // MEMORY ADDRESS HOLDING
    // =================================================

    // During IDLE, the live CPU address initiates the
    // synchronous memory read.
    //
    // During WAIT and RESPONSE, the captured address
    // keeps the memory address stable.

    wire [31:0] active_addr;

    assign active_addr =
        (state == STATE_IDLE) ? mem_addr : request_addr;

    // =================================================
    // MEMORY WRITE CONTROL
    // =================================================

    // Writes happen only once, when a request is
    // accepted in IDLE.

    wire ram_write;
    wire protected_write;
    wire equipment_write;

    assign ram_write =
        (state == STATE_IDLE) &&
        mem_valid &&
        ram_sel &&
        (mem_wstrb != 4'b0000);

    assign protected_write =
        (state == STATE_IDLE) &&
        mem_valid &&
        protected_sel &&
        (mem_wstrb != 4'b0000);

    assign equipment_write =
        (state == STATE_IDLE) &&
        mem_valid &&
        (mem_addr == 32'hFFFF0004) &&
        mem_wstrb[0];

    // =================================================
    // PROGRAM ROM
    // =================================================

    wire [31:0] rom_rdata;

    program_rom rom (
        .clk(clk),
        .addr(active_addr[11:2]),
        .rdata(rom_rdata)
    );

    // =================================================
    // OPERATIONAL RAM
    // =================================================

    wire [31:0] ram_rdata;

    data_ram ram (
        .clk(clk),
        .addr(active_addr[11:2]),
        .wdata(mem_wdata),
        .wstrb(mem_wstrb),
        .write_en(ram_write),
        .rdata(ram_rdata)
    );

    // =================================================
    // PROTECTED RAM
    // =================================================

    wire [31:0] protected_rdata;

    protected_ram protected_mem (
        .clk(clk),
        .addr(active_addr[7:2]),
        .wdata(mem_wdata),
        .wstrb(mem_wstrb),
        .write_en(protected_write),
        .rdata(protected_rdata)
    );

    // =================================================
    // PERIPHERAL SUBSYSTEM
    // =================================================

    wire [31:0] sensor_data;
    wire equipment_state;

    sentinel_io io (
        .clk(clk),
        .resetn(resetn),

        .sensor_input(sensor_switches),
        .sensor_data(sensor_data),

        .control_write(equipment_write),
        .control_wdata(mem_wdata),
        .equipment_state(equipment_state),
        .equipment_led(equipment_led),

        .display_data(sensor_data[15:0]),

        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3)
    );

    // =================================================
    // AGENT COMMAND MAILBOX
    // =================================================

    wire [31:0] mailbox_status;
    wire [7:0]  mailbox_command_id;
    wire [7:0]  mailbox_resource_id;
    wire [1:0]  mailbox_operation;
    wire [31:0] mailbox_command_value;

    wire mailbox_ack;

    // Acknowledgement occurs once, when the CPU
    // transaction is accepted.

    assign mailbox_ack =
        (state == STATE_IDLE) &&
        mem_valid &&
        !mem_instr &&
        (mem_addr == 32'hFFFF0034) &&
        (|mem_wstrb) &&
        mem_wdata[0];

    sentinel_command_mailbox mailbox (
        .clk(clk),
        .resetn(resetn),

        .cmd_valid(cmd_valid),
        .cmd_ready(cmd_ready),

        .cmd_id(cmd_id),
        .resource_id(resource_id),
        .operation(operation),
        .command_value(command_value),

        .cpu_ack(mailbox_ack),

        .status(mailbox_status),
        .command_id(mailbox_command_id),
        .command_resource(mailbox_resource_id),
        .command_operation(mailbox_operation),
        .command_value_out(mailbox_command_value)
    );

    // =================================================
    // SENTINEL MONITOR
    // =================================================

    wire        fault_valid;
    wire [31:0] fault_addr_reg;
    wire [31:0] fault_info;

    wire [31:0] event_count;

    wire [4:0] trace_count;
    wire       trace_overflow;
    wire [35:0] trace_read_data;

    reg [3:0] trace_read_index;

    wire trace_clear;
    assign trace_clear = 1'b0;

    sentinel_monitor monitor (
        .clk(clk),
        .resetn(resetn),

        .violation(monitor_violation),
        .fault_addr(monitor_fault_addr),
        .fault_reason(monitor_fault_reason),
        .mem_instr(monitor_mem_instr),
        .mem_wstrb(monitor_mem_wstrb),

        .trace_valid(trace_valid),
        .trace_data(trace_data),

        .trace_enable(1'b1),
        .trace_clear(trace_clear),
        .trace_read_index(trace_read_index),

        .fault_valid(fault_valid),
        .fault_addr_reg(fault_addr_reg),
        .fault_info(fault_info),

        .event_count(event_count),

        .trace_count(trace_count),
        .trace_overflow(trace_overflow),
        .trace_read_data(trace_read_data)
    );

    // Trace index is updated only once, on acceptance.
    always @(posedge clk or negedge resetn) begin

        if (!resetn) begin
            trace_read_index <= 4'd0;
        end

        else if (
            (state == STATE_IDLE) &&
            mem_valid &&
            !mem_instr &&
            (mem_addr == 32'hFFFF003C) &&
            (|mem_wstrb)
        ) begin
            trace_read_index <= mem_wdata[3:0];
        end

    end

    // =================================================
    // PERIPHERAL READ-DATA MULTIPLEXER
    // =================================================

    reg [31:0] peripheral_rdata_now;

    always @(*) begin

        peripheral_rdata_now = 32'h00000000;

        if (sensor_sel)
            peripheral_rdata_now = sensor_data;

        // Monitor diagnostic registers
        else if (mem_addr == 32'hFFFF0010)
            peripheral_rdata_now = {31'b0, fault_valid};

        else if (mem_addr == 32'hFFFF0014)
            peripheral_rdata_now = fault_addr_reg;

        else if (mem_addr == 32'hFFFF0018)
            peripheral_rdata_now = fault_info;

        else if (mem_addr == 32'hFFFF001C)
            peripheral_rdata_now = event_count;

        // Agent mailbox registers
        else if (mem_addr == 32'hFFFF0020)
            peripheral_rdata_now = mailbox_status;

        else if (mem_addr == 32'hFFFF0024)
            peripheral_rdata_now = {24'b0, mailbox_command_id};

        else if (mem_addr == 32'hFFFF0028)
            peripheral_rdata_now = {24'b0, mailbox_resource_id};

        else if (mem_addr == 32'hFFFF002C)
            peripheral_rdata_now = {30'b0, mailbox_operation};

        else if (mem_addr == 32'hFFFF0030)
            peripheral_rdata_now = mailbox_command_value;

        // Trace registers
        else if (mem_addr == 32'hFFFF0038)
            peripheral_rdata_now = {
                23'b0,
                trace_overflow,
                3'b000,
                trace_count
            };

        else if (mem_addr == 32'hFFFF0040)
            peripheral_rdata_now = trace_read_data[31:0];

    end

    // =================================================
    // TRANSACTION STATE MACHINE
    // =================================================

    always @(posedge clk or negedge resetn) begin

        if (!resetn) begin

            state <= STATE_IDLE;

            request_addr <= 32'b0;
            request_instr <= 1'b0;

            request_rom <= 1'b0;
            request_ram <= 1'b0;
            request_protected <= 1'b0;

            peripheral_read_data <= 32'b0;
            mem_rdata <= 32'b0;

        end

        else begin

            case (state)

                // -------------------------------------
                // IDLE: accept a new CPU transaction
                // -------------------------------------

                STATE_IDLE: begin

                    if (mem_valid) begin

                        request_addr <= mem_addr;
                        request_instr <= mem_instr;

                        request_rom <= rom_sel;
                        request_ram <= ram_sel;
                        request_protected <= protected_sel;

                        // Capture peripheral data before
                        // entering the wait state.
                        peripheral_read_data <=
                            peripheral_rdata_now;

                        state <= STATE_WAIT;

                    end

                end

                // -------------------------------------
                // WAIT: collect synchronous memory data
                // -------------------------------------

                STATE_WAIT: begin

                    if (request_rom)
                        mem_rdata <= rom_rdata;

                    else if (request_ram)
                        mem_rdata <= ram_rdata;

                    else if (request_protected)
                        mem_rdata <= protected_rdata;

                    else
                        mem_rdata <= peripheral_read_data;

                    state <= STATE_RESPONSE;

                end

                // -------------------------------------
                // RESPONSE: acknowledge CPU transaction
                // -------------------------------------

                STATE_RESPONSE: begin

                    state <= STATE_IDLE;

                end

                default: begin

                    state <= STATE_IDLE;

                end

            endcase

        end

    end

endmodule
