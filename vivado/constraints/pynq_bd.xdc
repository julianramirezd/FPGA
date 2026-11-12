## Constraints for Stage 3 (Block Design)
## Target board: PYNQ-Z2 (Digilent) - part xc7z020clg400-1
## (migrated from PYNQ-Z1; all pins used here are identical on both boards,
##  verified against PYNQ v2.7.0 boards/Pynq-Z2/base/vivado/constraints/base.xdc)
## Only led[3:0] and tick are external ports in hardware_wrapper
## sysclk, sw, and btn are provided via PS7 / AXI-Lite and MUST remain commented out.

## Clock signal (Provided by PS FCLK0 at 100 MHz, no external pin)
#set_property -dict { PACKAGE_PIN H16   IOSTANDARD LVCMOS33 } [get_ports { sysclk }];
#create_clock -add -name sys_clk_pin -period 8.00 -waveform {0 4} [get_ports { sysclk }];

## Switches (Controlled via AXI-Lite in Stage 3, no external pins)
#set_property -dict { PACKAGE_PIN M20   IOSTANDARD LVCMOS33 } [get_ports { sw[0] }];
#set_property -dict { PACKAGE_PIN M19   IOSTANDARD LVCMOS33 } [get_ports { sw[1] }];

## Tick output on RGB LED 4 Blue
set_property -dict { PACKAGE_PIN L15   IOSTANDARD LVCMOS33 } [get_ports { tick }]; # Sch=led4_b

## 4 User LEDs
set_property -dict { PACKAGE_PIN R14   IOSTANDARD LVCMOS33 } [get_ports { led[0] }]; # Sch=led[0]
set_property -dict { PACKAGE_PIN P14   IOSTANDARD LVCMOS33 } [get_ports { led[1] }]; # Sch=led[1]
set_property -dict { PACKAGE_PIN N16   IOSTANDARD LVCMOS33 } [get_ports { led[2] }]; # Sch=led[2]
set_property -dict { PACKAGE_PIN M14   IOSTANDARD LVCMOS33 } [get_ports { led[3] }]; # Sch=led[3]

## Buttons (Controlled via AXI-Lite in Stage 3, no external pins)
#set_property -dict { PACKAGE_PIN D19   IOSTANDARD LVCMOS33 } [get_ports { btn[0] }];
#set_property -dict { PACKAGE_PIN D20   IOSTANDARD LVCMOS33 } [get_ports { btn[1] }];
#set_property -dict { PACKAGE_PIN L20   IOSTANDARD LVCMOS33 } [get_ports { btn[2] }];
#set_property -dict { PACKAGE_PIN L19   IOSTANDARD LVCMOS33 } [get_ports { btn[3] }];
