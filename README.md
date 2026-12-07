# Project UAS — SoC PicoRV32 dengan TM1638

**TKEE262703 Digital IC Design — Universitas Gadjah Mada**

- **Nama**: Rafi Rabbani M
- **NIM**: 22/498174/TK/54632
- **Board**: iCESugar V1.5 (iCE40UP5K-SG48) + modul LED&KEY TM1638

## Video Demo

[[Link video demo]([https://ISI-LINK-VIDEO-DI-SINI](https://drive.google.com/file/d/1JcSYhjUVx41oQRqAFmFcQvl61WZYk0PP/view?usp=drivesdk))}

## Deskripsi

System on Chip berbasis prosesor RISC-V **PicoRV32** yang terhubung ke empat periferal
melalui **AXI4-Lite interconnect** (1 master, 4 slave). Program di ROM menampilkan angka
**12345678** di display 7-segmen TM1638 dan mengedipkan LED merah on-board lewat GPIO
sebagai tanda prosesor berjalan.

```
                    PicoRV32 (m0)
                         | bus_picorv32
              AXI4-Lite Interconnect (s0)
        m0 /        m1 |        m2 |        \ m3
   bus_rom      bus_ram       bus_gpio      bus_tm1638
     ROM          RAM           GPIO          TM1638
```

Template: https://github.com/arumdapta98/oss-cad-suite-tcl-template
(dikembangkan dari *Template Project UAS SoC PicoRV32 V2* dari dosen)

## Peta Alamat

| Slave | Modul | Alamat |
|---|---|---|
| m0 | ROM (`axi4_lite_rom.v`, 4 KB) | `0x0000_0000` – `0x0000_FFFF` |
| m1 | RAM (`axi4_lite_ram.v`, 4 KB) | `0x0001_0000` – `0x0001_FFFF` |
| m2 | GPIO (`axi4_lite_gpio.v`) | `0x0002_0000` – `0x0002_FFFF` |
| m3 | TM1638 (`axi_tm1638.v`) | `0x0003_0000` – `0x0003_FFFF` |

### Register TM1638 (`axi_tm1638.v`)

| Offset | Nama | Akses | Keterangan |
|---|---|---|---|
| `0x00` | DISPLAY | R/W | 8 digit heksadesimal, `[31:28]` = digit paling kiri |
| `0x04` | LEDS | R/W | bit 0 = LED1 … bit 7 = LED8 |
| `0x08` | KEYS | R | bit 0 = S1 … bit 7 = S8 (tidak dipakai, lihat catatan) |

Driver di dalam modul me-refresh TM1638 terus-menerus (sekitar 0,8 ms per putaran):
perintah `0x40` → `0xC0` + 16 byte data → `0x8F` → `0x42` + baca 4 byte tombol.

Catatan: register KEYS tidak dipakai karena soal hanya meminta menampilkan angka. Pada board,
plugin slang tidak membentuk buffer tri-state dari `1'bz`, sehingga pin DIO selalu menjadi
output dan pembacaan tombol tidak berfungsi tanpa primitif `SB_IO`.

### Register GPIO (`axi4_lite_gpio.v`)

| Offset | Nama | Keterangan |
|---|---|---|
| `0x00` | GPIO_DATA | tulis = output, baca = nilai pin |
| `0x04` | GPIO_DIR | 1 = output, 0 = input |

## Struktur Folder

```
├── Makefile
├── setenv-oss.bat                      # sesuaikan dengan lokasi OSS CAD Suite
├── cons/pcf/top_soc_picorv32_icesugarv15.pcf
├── firmware/
│   ├── make_firmware.py                # assembler + emulator RV32I, membuat firmware*.hex
│   └── firmware.lst                    # listing program (alamat, kode mesin, assembly)
├── rtl/soc_picorv32/
│   ├── top_soc_picorv32.sv             # top level SoC
│   ├── interfaces/if_axi4_lite.sv
│   ├── interconnect/axi4_lite_interconnect_m1s4.v
│   ├── peripherals/                    # ROM, RAM, GPIO, TM1638, firmware*.hex
│   ├── picorv32/
│   └── wrapper/                        # penghubung modul <-> SystemVerilog interface
├── tb/top_soc_picorv32_tb.v            # testbench (make sim)
└── tcl/
    ├── top_soc_picorv32.tcl            # skrip sintesis Yosys
    └── top_soc_picorv32_sim.tcl        # menyiapkan model simulasi untuk iVerilog
```

## Wiring

| Modul TM1638 | iCESugar |
|---|---|
| VCC | 3V3 (header J2) |
| GND | GND (header J2) |
| STB | P10 (atau P9) |
| CLK | P3 (atau P2) |
| DIO | P48 (atau P47) |

Pada soket PMOD1, dihitung dari sisi konektor micro-USB: kolom 1 = P10/P9, kolom 3 = P3/P2,
kolom 4 = P48/P47. Sinyal STB, CLK, dan DIO dikeluarkan di kedua baris PMOD1, jadi kabel boleh
dipasang di baris mana saja.

- LED RGB on-board dipakai oleh GPIO (`gpio[0]` = merah, `gpio[2]` = hijau, `gpio[3]` = biru,
  aktif LOW). Jumper **J6** harus terpasang.
- **Reset** = DIP switch SW1 (pin 18), aktif HIGH. Jika LED merah tidak berkedip, ubah posisi SW1.
- Pin 10/3/48 dipakai TM1638 (bukan 9/4/2 seperti di slide) karena susunan ini yang sudah
  terverifikasi berfungsi di board pada Tugas 5 dan UTS.

## Cara Menjalankan (Windows, Command Prompt)

```
setenv-oss.bat
make syn      # sintesis  -> build/build_soc_picorv32/top_soc_picorv32_netlist.json
make sim      # simulasi  -> mencetak isi display TM1638 dari waveform pin
make pnr      # place & route
make bit      # bitstream -> build/build_soc_picorv32/bitstream/top_soc_picorv32.bin
make prog     # flash ke iCESugar
```

`make sim` membaca RTL dengan Yosys + plugin slang, menuliskannya kembali sebagai Verilog biasa
(karena iVerilog belum mendukung SystemVerilog interface), lalu menjalankannya di iVerilog.
Testbench merakit ulang byte yang dikirim ke pin TM1638 dan mencetak isi display setiap kali
berubah (contoh format, angka waktunya akan berbeda):

```
    0.123 ms | TM1638 DISPLAY = 00000000 | LED1..8 = 00000000 | GPIO[0] (LED merah) = 1
    0.456 ms | TM1638 DISPLAY = 12345678 | LED1..8 = 00000000 | GPIO[0] (LED merah) = 0
=== HASIL: display menampilkan 12345678 -> SoC BERJALAN ===
```

Waveform tersimpan di `build/sim_soc_picorv32/top_soc_picorv32_tb.vcd` (buka dengan GTKWave).

## Firmware

OSS CAD Suite tidak menyertakan compiler RISC-V, sehingga program ditulis dalam assembly RV32I
dan dirakit oleh `firmware/make_firmware.py` (15 instruksi). Skrip ini juga menjalankan program
di emulator RV32I untuk memastikan isi DISPLAY benar sebelum hex dibuat. Ringkasan program:

1. `s0` = base GPIO, `s1` = base TM1638, `s2` = `0x12345678` (satu nibble = satu digit).
2. Tulis `s2` ke DISPLAY; hardware mengubah tiap nibble menjadi pola 7-segmen.
3. Balik LED merah lewat GPIO, tunda ±0,5 detik, ulangi dari langkah 2.

Untuk menampilkan angka lain, ubah nilai `li s2, 0x12345678` di `make_firmware.py`.

Untuk mengubah program: edit bagian `SRC` di `make_firmware.py`, jalankan
`python make_firmware.py`, lalu `make syn pnr bit prog`.

## Perubahan dari Template Dosen

| File | Perubahan | Alasan |
|---|---|---|
| `peripherals/axi_tm1638.v` | baru | slave AXI4-Lite + driver protokol TM1638 |
| `wrapper/axi_tm1638_wrapper.sv` | baru | menghubungkan `axi_tm1638` ke `if_axi4_lite` |
| `wrapper/axi4_lite_ram_wrapper.sv` | diisi | di template masih kosong |
| `wrapper/axi4_lite_rom_wrapper.sv` | sinyal tulis ROM diikat 0 | sebelumnya mengambang |
| `top_soc_picorv32.sv` | tambah bus/slave TM1638, power-on reset | slot m3 sebelumnya tidak terpakai |
| `axi4_lite_rom.v`, `axi4_lite_ram.v` | 16 KB → 4 KB | Block RAM iCE40UP5K hanya 120 Kbit |
| `firmware.hex` | format 1 word 32-bit per baris | file lama berisi 1 byte per baris, tidak cocok dengan memori 32-bit |
| `Makefile` | tambah `sim`; perbaiki `pnr`, `bit`, `prog` | `$(TOP_LEVEL)` tidak terdefinisi, `prog` menunjuk file yang tidak ada |
| `tcl/top_soc_picorv32.tcl` | baru (nama sesuai soal) | sintesis + salin firmware ke folder build |
| `cons/pcf/...pcf` | tambah pin TM1638 (dua baris PMOD1), GPIO 0/2/3 ke LED RGB | sinyal TM1638 tersedia di kedua baris soket |
