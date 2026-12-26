# RV32I-Sentinel
### A Hardware-Enforced Security and Runtime Monitoring Framework for AI-Integrated Edge Systems

> **What if the hardware itself could decide what software is allowed to do?**

As computing systems become increasingly autonomous, intelligent and interconnected, the boundary between software decisions and physical-world consequences becomes thinner. Edge devices are no longer just executing predefined instructions; they increasingly host intelligent workloads, interact with sensors, control equipment and participate in critical infrastructure.

Yet, conventional embedded architectures often rely heavily on software-level mechanisms to enforce access restrictions and operational boundaries.

**RV32I-Sentinel explores a different approach: bringing security enforcement closer to the processor and making it an integral part of the hardware execution environment.**

Built around a lightweight RISC-V processor, RV32I-Sentinel is an FPGA-oriented hardware architecture designed to enforce memory-access permissions, detect unauthorized operations and provide runtime execution visibility. It establishes a foundation for more accountable and controlled execution in resource-constrained edge systems, including environments where AI-driven software interacts with physical devices.

---

## 1. Project Overview

RV32I-Sentinel is a hardware security and runtime monitoring framework built around the [PicoRV32](https://github.com/YosysHQ/picorv32) RISC-V processor.

The architecture integrates a processor execution environment with hardware-enforced memory-region access control, protected memory, peripheral interfaces and a runtime monitoring subsystem.

Rather than treating security as an entirely external software responsibility, the system places enforcement mechanisms within the processor's hardware-facing execution and memory-access pathways.

### Core objectives

- **Hardware-enforced access control:** Restrict unauthorized memory and peripheral operations.
- **Runtime monitoring:** Observe processor execution and maintain trace information.
- **Memory protection:** Enforce access restrictions across defined memory regions.
- **Peripheral security:** Provide controlled interactions with sensors and equipment.
- **Execution visibility:** Record security violations and expose monitoring information to external interfaces.
- **Resource efficiency:** Explore practical security enforcement within the constraints of lightweight FPGA-based embedded systems.

### Technology stack

| Component | Technology |
|---|---|
| Processor architecture | RISC-V RV32I |
| Processor core | PicoRV32 |
| Hardware description | Verilog |
| FPGA platform | Terasic DE2 |
| FPGA device | Cyclone II EP2C35 |
| FPGA development | Quartus II 9.1 Web Edition |
| Simulation | ModelSim-Altera 6.5b |
| Communication | UART |
| Implementation language | Verilog HDL |

---

## 2. System Architecture

The architecture is organized around five functional layers:

1. **Processor execution:** The PicoRV32 core executes RV32I instructions.
2. **Access-control enforcement:** Hardware logic validates memory and peripheral transactions against predefined access permissions.
3. **Runtime monitoring:** Execution events, violations and monitoring information are recorded.
4. **Peripheral and equipment interface:** The processor interacts with mapped sensors and equipment through controlled interfaces.
5. **External communication:** UART provides an interface for external agents to communicate with the system.

### High-level architecture

```mermaid
flowchart TB
    A["Software / Firmware"] --> B["PicoRV32 Processor Core"]
    B --> C["Hardware Access-Control Layer"]

    C --> D["Memory & Peripheral Interconnect"]

    D --> E["ROM"]
    D --> F["RAM"]
    D --> G["Protected RAM"]
    D --> H["Sensor Interface"]
    D --> I["Equipment Controller"]

    C --> J["Runtime Monitoring Unit"]

    J --> K["Violation Detection"]
    J --> L["Execution Trace"]
    J --> M["Monitoring Registers"]

    M --> N["UART / External Agent"]
    I --> N

    style C fill:#dceafe,stroke:#2563eb,color:#172554
    style J fill:#dcfce7,stroke:#16a34a,color:#14532d
```

*Conceptual representation of the system architecture. The diagram illustrates functional relationships rather than every RTL signal connection.*

### 2.1 Processor Execution Environment

The system uses PicoRV32 as its processor core, configured for a lightweight RV32I execution environment.

The implementation uses:

- RV32I instruction execution.
- Trace-enabled processor configuration.
- No compressed instruction extension.
- No multiplication or division extension.
- No interrupt extension.

The processor provides the execution foundation, while the surrounding hardware establishes the access-control and monitoring infrastructure.

### 2.2 Hardware Access-Control Layer

The access-control subsystem evaluates memory transactions and determines whether an operation is permitted within the defined system memory map.

The current implementation recognizes several violation categories:

| Violation code | Description |
|---|---|
| `0` | No violation |
| `1` | Write to read-only region |
| `2` | Read from write-only region |
| `3` | Instruction fetch from non-executable region |
| `4` | Access to unmapped address |
| `5` | Invalid access type |

Unauthorized transactions are identified by the hardware enforcement logic, with violation information made available to the monitoring subsystem.

This creates an enforcement boundary between processor execution and the resources accessible to software.

### 2.3 Memory Protection and Address Mapping

The architecture uses a memory-mapped organization to define the processor's interaction with internal memory, protected regions, peripherals and monitoring registers.

#### Current memory map

| Address range | Resource | Purpose |
|---|---|---|
| `0x00000000 – 0x00000FFF` | ROM | Program storage |
| `0x00001000 – 0x00001FFF` | RAM | General-purpose data memory |
| `0x00002000 – 0x000020FF` | Protected RAM | Restricted memory region |
| `0xFFFF0000` | Sensor | Sensor interface |
| `0xFFFF0004` | Equipment | Equipment-control interface |
| `0xFFFF0010 – 0xFFFF001C` | Monitor registers | Runtime monitoring information |
| `0xFFFF0020 – 0xFFFF0034` | Mailbox | External communication interface |
| `0xFFFF003C` | Trace index | Trace-buffer indexing |

The protected RAM region is intended to demonstrate the enforcement of memory permissions independently of software-level access checks.

### 2.4 Runtime Monitoring Subsystem

The monitoring subsystem provides visibility into processor activity and security-related events.

Its current functionality includes:

- Processor execution trace collection.
- Security violation reporting.
- Access-permission status.
- Trap and fault indication.
- Monitoring register access.
- Trace-buffer indexing and overflow indication.

The trace infrastructure provides a means of inspecting execution activity and investigating security-related events.

### 2.5 Peripheral and External Communication

RV32I-Sentinel also incorporates interfaces for interacting with external resources.

The current architecture includes:

- Memory-mapped sensor access.
- Memory-mapped equipment control.
- UART-based external communication.
- Mailbox registers for communication with an external agent.

The UART communication interface uses a framed protocol:

`A5 | ID | RESOURCE | OP | VALUE[4] | XOR`

The protocol provides message identification, resource selection, operation information, a value field and an XOR-based integrity check.

---

## 3. Hardware Implementation

The design targets the Terasic DE2 FPGA development board, featuring an Intel/Altera Cyclone II EP2C35 FPGA.

The FPGA implementation provides a physical platform for evaluating the architecture beyond software simulation.

### Target platform

| Parameter | Configuration |
|---|---|
| Development board | Terasic DE2 |
| FPGA | EP2C35F672C6 |
| Clock frequency | 50 MHz |
| UART baud rate | 115200 |
| UART format | 8-N-1 |
| Reset interface | KEY0, active-low |
| Status interface | Green LEDs |
| Display interface | Four seven-segment displays |

### FPGA status indicators

The top-level FPGA interface exposes the following status signals:

| Indicator | Function |
|---|---|
| LEDG0 | Equipment status |
| LEDG1 | Security violation |
| LEDG2 | Access permitted |
| LEDG3 | Trap indication |
| LEDG4 | Protocol error |
| LEDG8:5 | Fault reason |

These indicators provide a straightforward way to observe important system states during physical evaluation.

### Implementation resource utilization

An implementation report recorded the following resource usage:

| Resource | Utilization | Available |
|---|---:|---:|
| Logic elements | 5,487 | 33,216 |
| Registers | 3,526 | 34,593 |

This corresponds to approximately 16.5% logic-element utilization and 10.2% register utilization.

A separate protected-memory refactoring stage recorded 1,618 logic elements and 2,080 bits of memory, with zero compilation errors.

*These figures represent implementation reports from their respective design stages and should not be interpreted as measurements from an identical compilation configuration.*

---

## 4. Verification and Testing

Verification is an essential part of RV32I-Sentinel.

The system has been evaluated through simulation scenarios designed to examine normal processor execution, memory protection, runtime monitoring and communication with external agents.

### Verification results

| Test scenario | Expected behaviour | Observed result |
|---|---|---|
| Baseline processor execution | Normal instruction execution without security violations | PASS |
| General RAM operation | Valid memory transactions execute successfully | PASS |
| Protected-memory write | Unauthorized write is detected | PASS |
| Non-executable memory access | Instruction fetch is rejected | PASS |
| Unmapped-address access | Invalid address is detected | PASS |
| UART mailbox communication | External agent communication is processed | PASS |
| Runtime trace monitoring | Execution events are collected and indexed | PASS |
| Trace-buffer overflow | Overflow condition is reported | PASS |

### Selected verification observations

**Baseline execution**

- 66 trace events recorded.
- RAM location 0 contained the expected value of 12.
- Equipment remained OFF.
- No security trap was observed.

**UART mailbox communication**

- 13,086 trace events recorded during the communication test.
- Mailbox communication was successfully exercised.

**Protected-memory enforcement**

- Unauthorized write to `0x2000` detected.
- Violation reason: `1` (write to read-only region).

**Execution-permission enforcement**

- Non-executable memory access detected.
- Violation reason: `3`.

**Address validation**

- Unmapped-address access detected.
- Violation reason: `4`.

**Trace monitoring**

- Trace-buffer indexing exercised.
- Buffer capacity and overflow reporting evaluated.

*PASS denotes the observed outcome of the corresponding simulation test, not a claim of formal verification or exhaustive security validation.*

---

## 5. Repository Structure

The repository is organized to separate hardware implementation, simulation, firmware, FPGA configuration and documentation.

```text
RV32I-Sentinel/
│
├── README.md
│
├── rtl/
│   ├── vendor/
│   │   └── picorv32.v
│   ├── security/
│   ├── monitoring/
│   ├── peripherals/
│   └── ...
│
├── sim/
│   ├── testbenches/
│   ├── firmware/
│   └── results/
│
├── firmware/
│
├── fpga/
│   ├── constraints/
│   └── ...
│
├── docs/
│   ├── architecture.md
│   ├── memory-map.md
│   └── verification.md
│
├── hardware/
│
├── media/
│   ├── architecture.png
│   ├── simulation/
│   └── fpga/
│
├── .gitignore
└── LICENSE
```

*The tree represents the intended logical organization. Directory names should be synchronized with the actual repository contents as the project evolves.*

---

## 6. Reproducing the Project

The development environment used for this project includes:

- Quartus II 9.1 Web Edition.
- ModelSim-Altera 6.5b.
- Terasic DE2 FPGA development board.

### Getting started

Clone the repository:

```bash
git clone https://github.com/emmanuel-orebiyi1/RV32I-Sentinel.git
cd RV32I-Sentinel
```

Open the Quartus project using the supplied `.qpf` project file.

For simulation:

1. Open ModelSim-Altera.
2. Configure the project simulation environment.
3. Compile the required RTL modules and testbenches.
4. Run the desired verification scenario.
5. Inspect the waveform and simulation transcript.

For FPGA implementation:

1. Open the Quartus project.
2. Confirm the target device and pin assignments.
3. Compile the design.
4. Review resource utilization and compilation reports.
5. Program the Terasic DE2 board using the generated programming file.

*Exact compilation commands and testbench invocation instructions will be documented as the simulation scripts and project organization are finalized.*

---

## 7. Design Philosophy and Research Direction

RV32I-Sentinel is motivated by an increasingly important question in embedded computing:

**How can we make intelligent edge systems more accountable at the hardware level?**

As AI-integrated systems evolve from passive inference engines into systems capable of initiating actions, interacting with machinery and influencing physical processes, the importance of enforcing operational boundaries becomes increasingly significant.

A software-controlled system should not necessarily have unrestricted authority over every resource connected to it.

RV32I-Sentinel explores the possibility of establishing hardware-enforced boundaries around processor access, memory operations and peripheral interactions.

### Potential research and development extensions

The following are prospective directions rather than claims of completed functionality:

- **AI workload isolation:** Investigating hardware-enforced execution boundaries for AI-integrated edge workloads.
- **Privilege and trust domains:** Exploring more granular permission models and execution privilege separation.
- **Advanced runtime anomaly detection:** Developing mechanisms to identify abnormal execution patterns.
- **Secure sensor-to-actuator pathways:** Investigating hardware-enforced authorization for physical device interactions.
- **Tamper-resistant monitoring:** Exploring protected trace storage and more robust event reporting.
- **Hardware performance evaluation:** Measuring the area, timing and performance overhead introduced by security enforcement.

Ultimately, the project seeks to explore how lightweight hardware architectures can contribute to safer, more transparent and more dependable intelligent embedded systems.

---

## 8. Current Development Status

RV32I-Sentinel is an evolving hardware engineering and research project.

| Component | Status |
|---|---|
| PicoRV32 integration | Implemented |
| Memory-mapped architecture | Implemented |
| Hardware access-control logic | Implemented |
| Protected memory enforcement | Implemented and simulated |
| Runtime trace infrastructure | Implemented and simulated |
| Violation reporting | Implemented and simulated |
| UART mailbox interface | Implemented and simulated |
| Simulation verification scenarios | Executed |
| Quartus FPGA compilation | Completed |
| Physical FPGA evaluation | Ongoing |

The distinction between simulation verification, FPGA compilation and physical hardware validation is intentional. Each represents a different stage of engineering confidence.

---

## 9. Acknowledgements and References

RV32I-Sentinel uses [PicoRV32](https://github.com/YosysHQ/picorv32), a size-optimized RISC-V CPU core by Clifford Wolf and collaborators.

The original processor implementation and its applicable licensing terms are retained in the vendor source directory.

Additional references and documentation will be included as the project develops.

---

## 10. Author

**Emmanuel Orebiyi**

Computer Engineering Undergraduate | Hardware Engineering | Robotics | Intelligent Systems

Interested in the intersection of embedded computing, hardware architecture, robotics and Physical AI, with particular attention to building efficient and dependable intelligent systems.

- GitHub: [@emmanuel-orebiyi1](https://github.com/emmanuel-orebiyi1)
- Project: [RV32I-Sentinel](https://github.com/emmanuel-orebiyi1/RV32I-Sentinel)

---

*Building hardware that doesn't just execute instructions, but understands the boundaries within which it should operate.*

**RV32I-Sentinel — Security closer to the silicon.**