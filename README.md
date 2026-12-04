module baud_gen (
    input  wire        PCLK,
    input  wire        PRESETn,
    input  wire        enable,
    input  wire [15:0] baud_div,
    output reg         tick_16x
);
    reg [15:0] counter;

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            counter  <= 16'd0;
            tick_16x <= 1'b0;
        end else if (!enable) begin
            counter  <= 16'd0;
            tick_16x <= 1'b0;
        end else begin
            if (counter >= baud_div) begin
                counter  <= 16'd0;
                tick_16x <= 1'b1;
            end else begin
                counter  <= counter + 16'd1;
                tick_16x <= 1'b0;
            end
        end
    end
endmodule


# AMBA APB-to-UART Protocol Bridge (Verilog HDL)

![Language](https://img.shields.io/badge/HDL-Verilog-blue)
![Protocol](https://img.shields.io/badge/Bus-AMBA%20APB-green)
![Interface](https://img.shields.io/badge/Interface-UART%20(8N1)-orange)
![Tools](https://img.shields.io/badge/Tools-Xilinx%20Vivado%20%7C%20Icarus%20Verilog-lightgrey)

## 📌 Overview
The **AMBA APB-to-UART Protocol Bridge** is a synthesizable System-on-Chip (SoC) peripheral IP written in **Verilog HDL**. It bridges a high-speed, 32-bit parallel **AMBA APB (Advanced Peripheral Bus)** slave interface to an asynchronous, bit-serial **UART** communication interface. 

To decouple bus transfer speeds from slow serial baud rates without dropping data, the design integrates parameterized **8-bit × 16-depth synchronous TX and RX FIFOs**, a **16× oversampling baud-rate generator**, and a **2-flip-flop input synchronizer** to prevent metastability.

---

## 🏗️ System Architecture

```text
                       AMBA APB BUS (32-bit Parallel)
      PCLK, PRESETn, PADDR, PSEL, PENABLE, PWRITE, PWDATA, PRDATA, PREADY
                                     │
                                     ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                         apb_uart_top (Top Module)                       │
│                                                                         │
│  ┌─────────────────────────┐          ┌──────────────────────────────┐  │
│  │  APB Slave & Register   │  Write   │       TX Sync FIFO           │  │
│  │  Decoder                ├─────────►│       (8-bit x 16-depth)     │  │
│  │                         │          └──────────────┬───────────────┘  │
│  │  • CTRL       (0x0)     │                         │                  │
│  │  • BAUD_DIV   (0x4)     │                         ▼                  │
│  │  • STATUS     (0x8)     │          ┌──────────────────────────────┐  │
│  │  • DATA       (0xC)     │          │        UART TX FSM           │──┼──► uart_tx
│  │                         │          │  (IDLE -> START -> DATA ->   │  │
│  │                         │          │   STOP)                      │  │
│  │                         │          └──────────────────────────────┘  │
│  │                         │                         ▲                  │
│  │                         │          ┌──────────────┴───────────────┐  │
│  │                         │          │     Baud Rate Generator      │  │
│  │                         │          │     (16x Oversampling Tick)  │  │
│  │                         │          └──────────────┬───────────────┘  │
│  │                         │                         ▼                  │
│  │                         │          ┌──────────────────────────────┐  │
│  │                         │   Read   │       RX Sync FIFO           │  │
│  │                         │◄─────────┤       (8-bit x 16-depth)     │  │
│  └─────────────────────────┘          └──────────────▲───────────────┘  │
│                                                      │                  │
│                                       ┌──────────────┴───────────────┐  │
│                                       │  2-FF Sync + UART RX FSM     │◄─┼─── uart_rx
│                                       │  (Midpoint Start/Data Sample)│  │
│                                       └──────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────┘
