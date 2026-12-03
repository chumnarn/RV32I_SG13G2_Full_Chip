# หลักฐานการรัน

รัน `lab-final` ด้วย LibreLane 3.0.17 AppImage, Yosys 0.62, OpenROAD `dcf36133a369abc8f3c5e5738cd4d82e4903c0e0`, KLayout 0.30.7 และ Icarus Verilog 13.0 รุ่นพัฒนา ใช้ IHP Open PDK commit `c4b8b4e5e7a05f375cca3815d51b3a37721fbf5c`

| ไฟล์ | หลักฐาน |
| --- | --- |
| `rtl-sim.log`, `rtl_chip.vcd` | Chip-level RTL simulation ผ่านทั้งเส้นทางปกติ `0xA5` และเส้นทาง firmware fail `0x00` |
| `gls-post-pdn.log` | Functional GLS ของ unpowered netlist จาก `OpenROAD.GeneratePDN` ผ่านทั้งสองกรณี |
| `gls-post-cts.log` | Functional GLS ของ unpowered netlist จาก `OpenROAD.ResizerTimingPostCTS` ผ่านทั้งสองกรณี |
| `gls-post-route.log` | Functional GLS ของ unpowered netlist จาก state หลัง routing ผ่านทั้งสองกรณี |
| `chip_top_sealed_pre_fill.gds.gz` | GDS ที่สร้างจริงหลัง SealRing ก่อนเติม dummy metal fill |
| `gds_sha256.txt` | SHA-256 ของ GDS เมื่อคลาย gzip |
| `lvs_sealed.netgen.json`, `lvs_sealed.log` | Netgen LVS ของ GDS ก่อน fill ผ่านและเทียบ circuits ได้ตรงกัน |
| `signoff_diagnostics/` | Process stats ที่ KLayout fill ถูกระบบหยุด และ density markers จากการทดสอบ Magic fill |
| `chip_top_routed.png` | ภาพ GDS จาก KLayout หลัง routing ก่อนเพิ่ม seal ring และ metal fill |
| `postroute_sta/` | Worst setup/hold slack จากรายงาน OpenSTA หลัง RC extraction ทั้งสาม corner |
| `pad_coordinates.csv` | ตำแหน่ง terminal center ทั้ง 26 จุดบน TopMetal2 ที่อ่านจาก PadRing DEF |
| `run_metrics.json` | Metrics ที่สกัดจากไฟล์ state ของ LibreLane ในขั้นที่รันเสร็จ |
| `flow_excerpt.log` | ข้อความที่เลือกจาก log เต็มเพื่ออ่านสถานะของ flow |

GNU RISC-V binutils 2.44 ประกอบ `firmware/smoke.S` ได้ตรงกับ `firmware/smoke.hex` และตรวจ byte order ตรงกับไฟล์ binary ด้วย `firmware/hex_to_bytes.py` ทดสอบ `make preflight sim` จากสำเนาที่แตก ZIP แยกจาก working directory แล้ว
