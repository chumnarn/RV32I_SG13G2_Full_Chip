# คู่มือสร้างชิป RV32I Multicycle ด้วย LibreLane และ IHP SG13G2

ชุดฝึกนี้นำแกน Multicycle จาก `WilliamHHL/RISCV_core_rv32i` มาต่อกับวงจรโหลดโปรแกรมและ I/O pad ของ IHP แล้วรันจาก RTL ไปจนถึง layout ระดับชิป ผู้เรียนสามารถเปลี่ยนโปรแกรมที่โหลดเข้าชิปได้โดยใช้ขาข้อมูลขนาด 8 บิตและ clock ร่วมกับตัวควบคุมภายนอก

## 1. รู้จักวงจรก่อนเริ่ม

| ส่วน | หน้าที่ | ไฟล์ |
| --- | --- | --- |
| RV32I Multicycle | Fetch, decode, execute, load/store และ writeback โดยรักษาจังหวะหน่วยความจำของแกนเดิม | `src/cpu/` |
| Boot loader และ IMEM | ประกอบ 4 ไบต์เป็นคำ 32 บิตแบบ little-endian แล้วเขียนลง IMEM ขนาด 64 คำ | `src/chip_core.v` |
| DMEM และ mailbox | DMEM 32 คำแบบ byte-write และผลลัพธ์ MMIO 8 บิต | `src/cpu/MEM.v` |
| Full-chip top | เชื่อมขาภายนอกกับ IHP I/O cells และ power pads | `src/chip_top.v` |
| Physical flow | Chip flow, floorplan, pad order, power rings/grid และ timing constraints | `librelane/` |
| โปรแกรมและ regression | โปรแกรม assembly, hex และ self-checking testbench ที่ขา chip | `firmware/`, `tests/` |

```mermaid
flowchart LR
    Pads["ขา boot และ clock"] --> Loader["วงจรโหลดโปรแกรม"]
    Loader --> IMEM["IMEM 256 B"]
    IMEM --> CPU["RV32I Multicycle"]
    CPU <--> DMEM["DMEM 128 B"]
    CPU --> Mailbox["Mailbox และสถานะ"]
    Mailbox --> Out["ขาเอาต์พุต"]
```

แกนเดิมมีโมเดลหน่วยความจำขนาดใหญ่และเรียก UART ผ่าน DPI ใน simulation ส่วนชุดฝึกนี้ใช้ standard cells สำหรับ IMEM/DMEM และส่งข้อมูลออกทาง mailbox ขนานที่ address เดิมของ UART การรัน CoreMark ต้องขยายหน่วยความจำและจัดซอฟต์แวร์ใหม่ ชุดทดสอบที่ให้มาครอบคลุมโปรแกรม smoke test สองเส้นทาง และผลอ้างอิง PPA จาก OpenLane ของต้นฉบับใช้คนละกระบวนการผลิต

| พื้นที่ | Address | พฤติกรรม |
| --- | --- | --- |
| IMEM | `0x0000_0000–0x0000_00FF` | Fetch คำที่โหลดเสร็จและ word-aligned ตำแหน่งอื่นคืน NOP |
| DMEM | `0x1000_0000–0x1000_007F` | LB/LBU, LH/LHU, LW, SB, SH, SW แบบ aligned ตามขนาด ต้องเขียนก่อนอ่านตำแหน่งที่ซอฟต์แวร์ยังไม่ได้กำหนดค่า |
| Mailbox | `0x2000_0000` | Store ที่ address นี้คัดลอก 8 บิตล่างและตั้ง `valid_PAD` |
| Load/store อื่น | นอกช่วงหรือ misaligned | Load คืน 0 และ store ถูกละเว้น ไม่มี architectural exception สำหรับกรณีเหล่านี้ |

## 2. เตรียมเครื่องมือและ PDK

ใช้ Linux x86-64 หรือ Ubuntu บน WSL2 และเก็บโปรเจกต์ใน filesystem ของ Linux เช่น `~/labs` เตรียม RAM ประมาณ 8–16 GB และพื้นที่ว่างอย่างน้อย 12 GB สำหรับ AppImage แบบแตกไฟล์ PDK และผลรัน ส่วน GUI บน WSL2 ใช้ WSLg

คู่เวอร์ชันที่ใช้ใน Lab คือ LibreLane **3.0.17** กับ PDK **`c4b8b4e5e7a05f375cca3815d51b3a37721fbf5c`** ตามรายการ PDK revision ของ LibreLane รุ่นนี้ หากผสม PDK รุ่นใหม่ที่เปลี่ยน `LIB` เป็น `CELL_LIBS` กับ LibreLane รุ่นนี้ การอ่าน PDK config อาจหยุดก่อนเริ่ม flow

```bash
unzip RV32I_SG13G2_Full_Chip.zip
cd RV32I_SG13G2_Full_Chip

mkdir -p tools
curl -fL https://github.com/librelane/librelane/releases/download/3.0.17/librelane-devshell-x86_64.AppImage \
  -o tools/librelane-3.0.17.AppImage
chmod +x tools/librelane-3.0.17.AppImage

mkdir -p "$PWD/tools/tmp"
export TMPDIR="$PWD/tools/tmp"
APPIMAGE_EXTRACT_AND_RUN=1 ./tools/librelane-3.0.17.AppImage
```

บรรทัดสุดท้ายเปิด shell ที่มีเครื่องมือ EDA พิมพ์คำสั่งต่อไปใน shell นั้น หากการ extract อัตโนมัติเจอพื้นที่ temp ไม่พอ ให้แตก AppImage ครั้งเดียวใน `tools/` แล้วเปิด `AppRun` จาก project root วิธีนี้เป็นวิธีที่ใช้ในการทดสอบชุดฝึก

```bash
(cd tools && ./librelane-3.0.17.AppImage --appimage-extract > extract.log)
appdir="$PWD/tools/squashfs-root"
APPDIR="$appdir" "$appdir/AppRun"
```

```bash
make pdk
make preflight
```

`make pdk` ใช้ Git ดาวน์โหลด IHP Open PDK แบบ sparse checkout และ checkout commit ที่ระบุ พร้อมติดตั้ง submodules `pycell4klayout-api` และ `pypreprocessor` ที่ Seal Ring ใช้ ถ้ามี PDK revision เดียวกันอยู่แล้ว ให้ `export PDK_ROOT=/absolute/path/to/pdks` โดย directory นี้ต้องมี `ihp-sg13g2/libs.tech/librelane/config.tcl` หากติดตั้งด้วย Git ตรวจ revision ได้ด้วย `git -C "${PDK_ROOT:-IHP-Open-PDK}" rev-parse HEAD`

## 3. ทดสอบ RTL และสร้างเฟิร์มแวร์

```bash
make sim
cat build/rtl-sim.log
```

ผลที่คาด

```text
PASS mailbox=a5 valid=1 done=1
PASS mailbox=00 valid=1 done=1
```

กรณีแรกโหลดโปรแกรม 17 คำผ่าน pads โปรแกรมล้างคำแรกของ DMEM ด้วย SW เขียน `0xA5` ลง byte lane 1 ด้วย SB แล้วตรวจ LBU และ LB เพื่อแยก unsigned กับ sign extension ก่อนเขียน mailbox และจบด้วย EBREAK กรณีที่สองเริ่มจาก reset และโหลดโปรแกรมใหม่โดยแก้ immediate ที่ใช้เปรียบเทียบเป็น `0xA4` เพื่อบังคับ BNE ให้กระโดดไปทาง fail ซึ่งเขียน `0x00` ลง mailbox หาก status หรือ byte ผิด หรือใช้เกิน 250 รอบหลังเริ่ม CPU testbench จะคืน exit code ล้มเหลว

`firmware/smoke.hex` อยู่ในชุดพร้อมใช้แล้ว ผู้สอนที่ติดตั้ง GNU RISC-V bare-metal binutils สามารถประกอบใหม่และตรวจความตรงกันแบบ byte-for-byte

```bash
make firmware
# หากชื่อชุดเครื่องมือเป็น xPack
make firmware RISCV_PREFIX=riscv-none-elf-
```

เมื่อเปลี่ยนโปรแกรม ให้ใช้ `.text` เริ่มที่ address 0, คำสั่ง 32 บิต และ image ยาวไม่เกิน 256 ไบต์ เปลี่ยนขนาด array และจำนวนรอบส่งคำใน testbench ให้ตรงกับ image ใหม่ รวมถึงค่า mailbox ที่คาด

## 4. รัน synthesis และอ่าน pre-PnR STA

```bash
make synth RUN=lab01
run=librelane/runs/synth-lab01
find "$run" -name 'chip_top.nl.v' -o -name '*synthesis.log'
```

ตรวจว่า netlist มี pad input 12 ตัว output 10 ตัว และ power pad 4 ตัว ตรวจ register count และ area ของ standard cells แยกจากพื้นที่ pads เพราะรายงาน Yosys รวมทั้งสองกลุ่ม หน่วยความจำถูก map เป็น flip-flops และ muxes ต้นทุนจึงเพิ่มเมื่อขยายความลึก

`make pads RUN=lab01` รันผ่าน pre-PnR STA ก่อนถึง pad ring ในแต่ละ corner ให้เปิด `sta.log` และตรวจว่า clock และ endpoints ถูกมองเห็น รายละเอียด constraints อยู่ใน `librelane/chip_top.sdc`

| รายการ | ค่าตั้งต้น |
| --- | --- |
| Clock port / CTS net | `clk_PAD` / `clk_pad/p2c` |
| Clock period / nominal duty | 100 ns หรือ 10 MHz / 50% |
| Input/output delay model | Boot inputs อ้างอิง falling edge ด้วย min 0 ns และ max 10 ns ส่วน outputs อ้างอิง rising edge ด้วย min 0 ns และ max 10 ns |
| Clock uncertainty | Setup 0.25 ns และ hold 0.05 ns เป็นสมมติฐานของ Lab ต้องคำนวณใหม่จาก clock source และบอร์ดจริง |
| Reset | `rst_n_PAD` เป็น asynchronous input สำหรับ reset synchronizer และตัด timing path จากขานี้ |
| Half-cycle paths | posedge-to-negedge ใน IMEM/DMEM และ negedge-to-posedge สำหรับการรับผล รอบ 100 ns ให้ nominal 50 ns ต่อครึ่งคาบก่อนหัก delay, skew และ uncertainty |

## 5. สร้าง pad ring และตรวจ floorplan

```bash
make pads RUN=lab01
find librelane/runs/pads-lab01 -path '*padring*' -name 'chip_top.def'
make openroad RUN=pads-lab01
```
หรือคำสั่งเต็ม เปิดด้วย OpenROAD
```bash
librelane --pdk ihp-sg13g2 --last-run --flow OpenInOpenRoad librelane/config.yaml
```
เปิดด้วย Klayout
```bash
librelane --pdk ihp-sg13g2 --last-run --flow OpenInKlayout librelane/config.yaml
```

| ด้านตาม config | Instance เรียงตามรายการใน YAML |
| --- | --- |
| South | `clk_pad`, `rst_n_pad`, `boot_write_pad`, `boot_run_pad`, `vss_pad`, `vdd_pad` |
| West | `boot_data7_pad` ถึง `boot_data0_pad` |
| North | `mailbox7_pad` ถึง `mailbox0_pad` |
| East | `done_pad`, `valid_pad`, `iovdd_pad`, `iovss_pad` |

เปิด `evidence/pad_coordinates.csv` เพื่อดูตำแหน่ง terminal center จาก DEF ของ run ที่ทดสอบ Die `1600 × 1600 µm` และ core box `[365,365,1235,1235] µm` ให้พื้นที่ขอบสำหรับ pad ring และ seal ring ตรวจ DEF ว่ามี pad 26 ตัว, bondpad 26 ตัว, corner ทั้งสี่มุม และ fillers ตามแนวขอบ หากพบ `PAD-0033` ให้ตรวจบรรทัด `PAD-0116` และส่วน `PINS` ใน DEF ว่า terminal ของ power nets ทั้งสี่ถูกสร้างจริง ใช้ layout สุดท้ายกับ pad coordinate report เพื่อจัดทำ package pinout เนื่องจากเลขขา package ขึ้นกับการเลือก package และ wire bonding

## 6. สร้าง PDN และตรวจไฟเลี้ยง

```bash
make pdn RUN=lab01
find librelane/runs/pdn-lab01 -path '*generatepdn*' -name 'chip_top.def'
make openroad RUN=pdn-lab01
```
หรือคำสั่งเต็ม เปิดด้วย OpenROAD
```bash
librelane --pdk ihp-sg13g2 --last-run --flow OpenInOpenRoad librelane/config.yaml
```
เปิดด้วย Klayout
```bash
librelane --pdk ihp-sg13g2 --last-run --flow OpenInKlayout librelane/config.yaml
```


`VDD/VSS` เป็น core domain และ `IOVDD/IOVSS` เป็น I/O domain nominal core 1.2 V และ I/O 3.3 V ตาม models ใน PDK ตรวจขอบเขตไฟเลี้ยงและข้อกำหนด pad จากเอกสาร IHP ก่อนต่อบอร์ดจริง ใน DEF ตรวจ `SPECIALNETS`, การเชื่อมจาก VDD/VSS pad ไปยัง core ring, ทางผ่าน straps และ standard-cell rails และการแยก rail ของ I/O

`librelane/pdn_cfg.tcl` ใช้ TopMetal1/TopMetal2 ตาม PDK และสร้าง core rings กว้าง 15 µm ตรวจ PDN log เพื่อยืนยัน grid ถูกสร้าง และตรวจ power connectivity/IR drop จาก run หลัง routing ประเมินกระแสและแรงดันจากเงื่อนไขโหลดจริงก่อนออกแบบบอร์ดหรือส่งผลิต

## 7. รัน full chip และตรวจผลแต่ละช่วง

```bash
# รันถึง GDS ที่มี seal ring
make sealed RUN=lab01 JOBS=4
```
เปิดดู layout ด้วย OpenROAD
```bash
librelane --pdk ihp-sg13g2 --last-run --flow OpenInOpenRoad librelane/config.yaml
```

```bash
# รันครบขั้น fill, density, DRC และ LVS
make full RUN=lab01 JOBS=4
```

ช่วง detailed routing มีหลายรอบ search-and-repair สำหรับงานระดับชิป ให้ติดตาม `librelane/runs/lab01/flow.log` ดู `DRT-0199` หลังแต่ละรอบ ค่า violation ในระหว่างรันจะเปลี่ยนได้และแยกจากผล DRC ของ Magic/KLayout

หากต้องการเทียบ LVS ของ GDS ที่มี seal ring จาก checkpoint เดิมก่อน fill ใช้คำสั่งต่อไปนี้หลัง `make sealed RUN=lab01`

```bash
seal_state=$(find librelane/runs/sealed-lab01 -path '*-klayout-sealring/state_out.json' | sort | tail -n 1)
test -s "$seal_state"
librelane --pdk ihp-sg13g2 --pdk-root "${PDK_ROOT:-$PWD/IHP-Open-PDK}" --manual-pdk \
  librelane/config.yaml --run-tag lvs-sealed-lab01 \
  --with-initial-state "$seal_state" --from Magic.SpiceExtraction --to Checker.LVS
```

ใช้ run tag ใหม่เมื่อเปลี่ยน RTL, SDC หรือ configuration เพื่อให้เปรียบเทียบผลได้ โฟลเดอร์ `librelane/runs/lab01/` มี `resolved.json`, logs และ snapshots ของแต่ละขั้น เมื่อ flow สำเร็จ ให้ตรวจ views ที่ `final/sealed-lab01/` สำหรับ `make sealed` และ `final/lab01/` สำหรับ `make full`

| ขั้น | สิ่งที่ตรวจ |
| --- | --- |
| Lint และ synthesis | RTL errors, unmapped cells, จำนวน cells และ warnings ที่ต้องพิจารณา |
| Global และ detailed placement | Utilization เทียบ density target 65%, overflow, legalization, pin accessibility |
| CTS | Clock root และ sink count, skew, insertion delay และ hold หลัง CTS |
| Global routing | Congestion และ overflow โดยเฉพาะบริเวณ pad-to-core |
| Detailed routing | Router DRC, shorts, opens และ antenna repair |
| RC extraction และ STA | Setup/hold WNS, TNS, violations ในทุก corner รวมทั้ง opposite-edge paths |
| Stream-out และ physical checks | XOR, DRC, antenna, seal ring, filler, density และ LVS ตามลำดับจริงใน `flow.log` |
| Export | GDS, DEF, netlist, powered netlist และรายงานที่ใช้ประกอบการประเมิน |

```bash
find final/lab01 -maxdepth 3 -type f | sort
find librelane/runs/lab01 -name '*metrics*' -o -name '*lvs*' -o -name '*drc*'
make openroad RUN=lab01
make klayout RUN=lab01
```
หรือคำสั่งเต็ม เปิดด้วย OpenROAD
```bash
librelane --pdk ihp-sg13g2 --last-run --flow OpenInOpenRoad librelane/config.yaml
```
เปิดด้วย Klayout
```bash
librelane --pdk ihp-sg13g2 --last-run --flow OpenInKlayout librelane/config.yaml
```
เกณฑ์ตรวจ timing คือ setup/hold WNS ≥ 0, TNS = 0 และจำนวน violations = 0 สำหรับ corners ที่ใช้ ตรวจ unconstrained endpoints และ timing exceptions ก่อนตีความตัวเลข สำหรับ layout ตรวจ DRC, antenna, density และ LVS แยกจากกัน และยืนยัน deck ตรวจ GDS ที่จะส่งจริง ตรวจรายการ exception `Checker.IllegalOverlap` ที่สืบทอดจาก template และให้ผู้รับผิดชอบ signoff ประเมินรายการ overlap จาก Magic extraction

## 8. รัน Gate-Level Simulation

```bash
make gls RUN=sealed-lab01
# หากใช้ make full RUN=lab01 ให้ใช้ make gls RUN=lab01
cat build/gls.log
```

ใช้ functional netlist ที่ `final/lab01/nl/chip_top.nl.v` กับ cell models ของ PDK และ testbench เดียวกับ RTL เพื่อยืนยัน behavior ของ mapped design สองกรณี หาก flow หยุดที่ physical checks ให้ชี้ `NETLIST=` ไปยัง unpowered netlist ของขั้นที่รันผ่านและบันทึกชื่อขั้นไว้กับหลักฐาน GLS แบบนี้ไม่มี SDF back-annotation ให้ใช้ extracted STA ในขั้น 7 สำหรับประเมินเวลา

## 9. ลำดับนำชิปขึ้นระบบ

สร้างรายการไบต์ที่ตัวควบคุมภายนอกจะส่งด้วยคำสั่งนี้

```bash
mkdir -p build
python3 firmware/hex_to_bytes.py firmware/smoke.hex > build/boot_bytes.hex
```

ให้ตัวควบคุมขับ boot data และ control หลัง falling edge และให้ชิปจับข้อมูลใน rising edge ถัดไปตาม timing model ใช้ `make sim VVP_ARGS=+vcd` เพื่อดูตัวอย่างลำดับขาที่ `build/chip.vcd`

1. ต่อ clock และ boot signals ผ่าน interface ที่เข้ากันได้กับ I/O domain ตั้ง `boot_write_PAD=0` และ `boot_run_PAD=0`
2. ค้าง `rst_n_PAD=0` อย่างน้อย 5 rising edges ขณะมี clock ปลด reset แล้วรออย่างน้อย 5 rising edges ก่อนส่งข้อมูล
3. ส่งข้อมูลบน `boot_data_PAD[7:0]` แบบ LSB byte ก่อน เช่น `100000b7` ส่ง `B7 00 00 10` ตั้ง `boot_write_PAD=1` และ `boot_run_PAD=0` ตัวโหลดรับหนึ่งไบต์ต่อ rising edge ที่ write เป็น 1 จึงส่งติดกันได้หากรักษา setup/hold
4. เมื่อส่งครบจำนวนคำ ปิด write และยก run หนึ่ง rising edge ตัวโหลดรับ run เมื่อมีอย่างน้อยหนึ่งคำเต็มและอยู่ที่ขอบคำ กรณี write และ run สูงพร้อมกันจะถูกละเว้น
5. อ่าน `mailbox_PAD` เมื่อ `valid_PAD=1` และ `done_PAD=1` ทั้งสองสถานะค้างจน reset ส่วน `done_PAD` บอกว่าเห็น EBREAK แกนยังเดินต่อ โปรแกรมจึงต้อง jump ไป park loop เอง
6. หากต้องการโหลดใหม่ ให้ reset และส่ง image ใหม่ RAM ข้อมูลไม่ถูกล้างโดย reset จึงต้องกำหนดค่าโดยซอฟต์แวร์ทุกครั้งที่ต้องการเนื้อหาที่ทราบค่า

ตัวอย่างนี้แสดง 4 รอบแรกของ image `smoke.hex` ค่าแต่ละแถวค้างผ่าน rising edge ที่ระบุ

| Rising edge หลังเริ่มโหลด | boot_write | boot_run | boot_data | การทำงาน |
| --- | --- | --- | --- | --- |
| 1 | 1 | 0 | `B7` | รับ bits [7:0] |
| 2 | 1 | 0 | `00` | รับ bits [15:8] |
| 3 | 1 | 0 | `00` | รับ bits [23:16] |
| 4 | 1 | 0 | `10` | เขียนคำ `0x100000B7` ลง IMEM[0] |
| 5–68 | 1 | 0 | ไบต์ที่เหลือ | โหลดอีก 16 คำ |
| 69 | 0 | 1 | ค่าใดก็ได้ | เปิดให้แกนเริ่ม fetch จาก PC = 0 |
| 70 เป็นต้นไป | 0 | 0 | ค่าใดก็ได้ | รอ `valid_PAD` และ `done_PAD` |

## 10. แก้ปัญหาจากหลักฐาน

| อาการ | จุดตรวจและวิธีแก้ |
| --- | --- |
| `Required PDK variable LIB` | ตรวจคู่ LibreLane/PDK และ `PDK_ROOT` เปิด config ของ stdcell ว่ามีชื่อตัวแปรตรงกับ release |
| `PAD-0100` หรือหา pad site ไม่พบ | ตรวจว่าอ่าน SG13G2 pad config และ LEF จริงและ site name ตรงกัน |
| `PAD-0902/0904` | ตรวจชื่อ power pad ใน source, powered netlist และ DEF ตรวจ `USE_POWER_PINS` กับการผูก `vdd/vss/iovdd/iovss` |
| `GPL-0302` | เทียบ actual utilization กับ target density และใช้ข้อมูล congestion ตัดสินใจเพิ่ม core area หรือปรับ density |
| `PSM-0069` | ตรวจว่า PDN เชื่อมถึง power pad และอยู่บน layer ที่เหมาะสม เปิด ODB ดู PG pins และ vias ก่อนแก้ค่า strap/ring |
| Timing ติดลบ | แยกว่าเป็น setup/hold และ full/half-cycle path เปิด report ของ corner ที่แย่ที่สุดก่อนแก้ RTL, floorplan หรือ constraints |
| Seal Ring แจ้ง `No module named cni` หรือหา `SG13_dev` ไม่พบ | ใช้ `make pdk` เพื่อเติม KLayout PCell submodules ให้ PDK เดิม แล้วรัน `make resume RUN=lab01 FROM=KLayout.SealRing` เพื่อใช้ checkpoint จาก run เดิม |
| Detailed router หยุดกะทันหัน | ตรวจพื้นที่ `TMPDIR`, RAM และไฟล์ `openroad-detailedrouting.process_stats.json` ย้าย AppImage extraction ไป disk และลด `DRT_THREADS` ใน 3.0.17 หาก RAM จำกัด |
| GLS หา module ไม่พบ | ตรวจ PDK model และ unpowered netlist ว่ามาจากคู่เวอร์ชันเดียวกัน รวม bondpad model ที่ให้มา |
| DRC/LVS/density fail | เปิดรายงานและ marker ใน KLayout ตรวจ geometry หรือ connectivity ต้นเหตุ แล้วรันใหม่ด้วย tag ใหม่ เก็บภาพและข้อความ error เพื่อเทียบผล |

หลักฐานที่ส่งใน Lab ควรมี RTL/GLS logs, clock/PDN/route reports, layout ภาพรวมที่เห็น pad ring, DRC/LVS reports และสรุป WNS/TNS ของแต่ละ corner ระบุ LibreLane version, PDK commit, run tag, configuration ที่เปลี่ยน และ GDS checksum หากสร้าง GDS สำเร็จ

## ผลที่วัดได้จากรัน lab-final

ผลหลัง detailed routing และแก้ antenna ด้วย diode มี OpenROAD router DRC = 0 Functional GLS จาก netlist หลัง routing ผ่านทั้งสองโปรแกรม ตารางนี้ใช้ worst slack (WS) เพื่อแสดง margin ที่เป็นบวก และ setup/hold TNS เท่ากับ 0 ทุก corner ตามงบเวลาใน SDC ของ Lab

| Corner | Setup WS (ns) | Hold WS (ns) |
| --- | ---: | ---: |
| Fast 1.32 V / −40 °C | +37.184 | +0.075 |
| Typical 1.20 V / 25 °C | +35.958 | +0.138 |
| Slow 1.08 V / 125 °C | +33.605 | +0.245 |

GDS ที่มี seal ring แนบไว้ใน `evidence/chip_top_sealed_pre_fill.gds.gz` พร้อม SHA-256 และผล Netgen LVS ซึ่งรายงานว่า circuits match uniquely การตรวจ KLayout antenna ที่ขั้นก่อนเพิ่ม seal ring ได้ 0 errors และ XOR ระหว่าง KLayout กับ Magic stream-out ได้ 0 differences

**สถานะ metal fill และ signoff** — บนเครื่องที่ใช้ทดสอบ KLayout fill ถูกระบบหยุดหลังใช้ RAM ประมาณ 7 GiB ตาม process stats การทดลอง Magic tile fill สร้าง GDS ได้ แต่ยังมี 4 density violations แม้แก้ alias layer ในสำเนา tech สำหรับทดสอบแล้ว โครงการจึงใช้ KLayout fill ของ PDK สำหรับ `make full` และให้ `make sealed` เป็นจุดส่งมอบ GDS สำหรับ Lab ที่ทำซ้ำได้ ต้องปิดผลตรวจ density และ DRC/LVS ของ layout หลัง fill ก่อนใช้เพื่อ signoff

เปิด GDS อ้างอิงและเทียบ checksum ได้จาก project root

```bash
mkdir -p build
gzip -dc evidence/chip_top_sealed_pre_fill.gds.gz > build/chip_top_sealed_pre_fill.gds
(cd build && sha256sum -c ../evidence/gds_sha256.txt)
klayout build/chip_top_sealed_pre_fill.gds
```

ดูผลทดสอบแต่ละขั้นใน `evidence/` ภายใน ZIP

## แหล่งอ้างอิง

- [RV32I upstream ที่ใช้](https://github.com/WilliamHHL/RISCV_core_rv32i/tree/9d2219502c9f099e269007365a1699c9731f2ffc)
- [IHP full-chip LibreLane template](https://github.com/IHP-GmbH/ihp-sg13-librelane-template/tree/2c7d3b39580f9d165306a008608b8fb28c616a02)
- [LibreLane 3.0.17](https://github.com/librelane/librelane/releases/tag/3.0.17) · [รายการ PDK revision](https://github.com/librelane/librelane/blob/3.0.17/librelane/pdk_hashes.yaml)
- [IHP Open PDK ที่ใช้ใน Lab](https://github.com/IHP-GmbH/IHP-Open-PDK/tree/c4b8b4e5e7a05f375cca3815d51b3a37721fbf5c)
