## Constraints for Stage 3 (Block Design)
## Target board: Arty Z7-20 (Digilent) - part xc7z020clg400-1
## Pines verificados contra el XDC oficial:
##   Digilent/digilent-xdc -> Arty-Z7-20-Master.xdc (Rev.B)
##
## External ports in hardware_wrapper: led[3:0], rgb_led4[2:0], rgb_led5[2:0].
## sysclk, sw, and btn are provided via PS7 / AXI-Lite and MUST remain commented out.

## Clock signal (Provided by PS FCLK0 at 100 MHz, no external pin)
#set_property -dict { PACKAGE_PIN H16   IOSTANDARD LVCMOS33 } [get_ports { sysclk }];
#create_clock -add -name sys_clk_pin -period 8.00 -waveform {0 4} [get_ports { sysclk }];

## Switches (Controlled via AXI-Lite in Stage 3, no external pins)
#set_property -dict { PACKAGE_PIN M20   IOSTANDARD LVCMOS33 } [get_ports { sw[0] }];
#set_property -dict { PACKAGE_PIN M19   IOSTANDARD LVCMOS33 } [get_ports { sw[1] }];

## RGB LEDs (Arty Z7-20: LD4 and LD5)
## rgb_ledX(2) = B, rgb_ledX(1) = G, rgb_ledX(0) = R. Active high.
set_property -dict { PACKAGE_PIN N15   IOSTANDARD LVCMOS33 } [get_ports { rgb_led4[0] }]; # Sch=LED4_R
set_property -dict { PACKAGE_PIN G17   IOSTANDARD LVCMOS33 } [get_ports { rgb_led4[1] }]; # Sch=LED4_G
set_property -dict { PACKAGE_PIN L15   IOSTANDARD LVCMOS33 } [get_ports { rgb_led4[2] }]; # Sch=LED4_B
set_property -dict { PACKAGE_PIN M15   IOSTANDARD LVCMOS33 } [get_ports { rgb_led5[0] }]; # Sch=LED5_R
set_property -dict { PACKAGE_PIN L14   IOSTANDARD LVCMOS33 } [get_ports { rgb_led5[1] }]; # Sch=LED5_G
set_property -dict { PACKAGE_PIN G14   IOSTANDARD LVCMOS33 } [get_ports { rgb_led5[2] }]; # Sch=LED5_B

## 4 User LEDs
set_property -dict { PACKAGE_PIN R14   IOSTANDARD LVCMOS33 } [get_ports { led[0] }]; # Sch=LED0
set_property -dict { PACKAGE_PIN P14   IOSTANDARD LVCMOS33 } [get_ports { led[1] }]; # Sch=LED1
set_property -dict { PACKAGE_PIN N16   IOSTANDARD LVCMOS33 } [get_ports { led[2] }]; # Sch=LED2
set_property -dict { PACKAGE_PIN M14   IOSTANDARD LVCMOS33 } [get_ports { led[3] }]; # Sch=LED3

## Buttons (Controlled via AXI-Lite in Stage 3, no external pins)
#set_property -dict { PACKAGE_PIN D19   IOSTANDARD LVCMOS33 } [get_ports { btn[0] }];
#set_property -dict { PACKAGE_PIN D20   IOSTANDARD LVCMOS33 } [get_ports { btn[1] }];
#set_property -dict { PACKAGE_PIN L20   IOSTANDARD LVCMOS33 } [get_ports { btn[2] }];
#set_property -dict { PACKAGE_PIN L19   IOSTANDARD LVCMOS33 } [get_ports { btn[3] }];
