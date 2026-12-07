#!/usr/bin/env python3
# make_firmware.py -- membuat firmware.hex untuk ROM SoC PicoRV32 (Project UAS)
#
# OSS CAD Suite tidak menyertakan compiler RISC-V, jadi program ditulis dalam
# assembly RV32I di bawah (variabel SRC) lalu dirakit oleh assembler kecil ini.
# Skrip juga menjalankan program di emulator RV32I untuk memeriksa hasilnya.
#
# Pemakaian (dari folder firmware/):
#     python make_firmware.py
# Hasil:
#     ../rtl/soc_picorv32/peripherals/firmware.hex      (untuk board)
#     ../rtl/soc_picorv32/peripherals/firmware_sim.hex  (untuk make sim)
#     firmware.lst                                       (listing alamat + kode mesin)
import sys
R={f'x{i}':i for i in range(32)}
R.update(zero=0,ra=1,sp=2,t0=5,t1=6,t2=7,s0=8,s1=9,a0=10,a1=11,s2=18,s3=19,s4=20,t3=28,t4=29,t5=30,t6=31)
def r(x): return R[x]
def enc_i(op,f3,rd,rs1,imm): return ((imm&0xfff)<<20)|(rs1<<15)|(f3<<12)|(rd<<7)|op
def enc_r(f7,f3,rd,rs1,rs2): return (f7<<25)|(rs2<<20)|(rs1<<15)|(f3<<12)|(rd<<7)|0x33
def enc_s(f3,rs1,rs2,imm): return (((imm>>5)&0x7f)<<25)|(rs2<<20)|(rs1<<15)|(f3<<12)|((imm&0x1f)<<7)|0x23
def enc_b(f3,rs1,rs2,off):
    o=off&0x1fff
    return (((o>>12)&1)<<31)|(((o>>5)&0x3f)<<25)|(rs2<<20)|(rs1<<15)|(f3<<12)|(((o>>1)&0xf)<<8)|(((o>>11)&1)<<7)|0x63
def enc_j(rd,off):
    o=off&0x1fffff
    return (((o>>20)&1)<<31)|(((o>>1)&0x3ff)<<21)|(((o>>11)&1)<<20)|(((o>>12)&0xff)<<12)|(rd<<7)|0x6f
def li_parts(v):
    v&=0xffffffff; lo=v&0xfff
    if lo>=0x800: lo-=0x1000
    hi=((v-lo)>>12)&0xfffff
    return hi,lo

def assemble(src):
    lines=[]; labels={}; pc=0
    for raw in src.splitlines():
        l=raw.split('#')[0].strip()
        if not l: continue
        if l.endswith(':'): labels[l[:-1]]=pc; continue
        op=l.split()[0]; args=[a.strip() for a in l[len(op):].split(',')] if len(l)>len(op) else []
        n=2 if op=='li' else 1
        lines.append((pc,op,args,raw.strip())); pc+=4*n
    out=[]; listing=[]
    for pc,op,a,raw in lines:
        def mem(s):
            off,reg=s.replace(')','').split('('); return int(off,0),r(reg)
        if op=='li':
            hi,lo=li_parts(int(a[1],0)); rd=r(a[0])
            ws=[(hi<<12)|(rd<<7)|0x37, enc_i(0x13,0,rd,rd,lo)]
        elif op=='lui': ws=[((int(a[1],0)&0xfffff)<<12)|(r(a[0])<<7)|0x37]
        elif op in('addi','andi','ori','xori'):
            f3={'addi':0,'andi':7,'ori':6,'xori':4}[op]; ws=[enc_i(0x13,f3,r(a[0]),r(a[1]),int(a[2],0))]
        elif op in('add','sub','sll','srl','and','or','xor'):
            f3,f7={'add':(0,0),'sub':(0,0x20),'sll':(1,0),'srl':(5,0),'and':(7,0),'or':(6,0),'xor':(4,0)}[op]
            ws=[enc_r(f7,f3,r(a[0]),r(a[1]),r(a[2]))]
        elif op=='lw': o,b=mem(a[1]); ws=[enc_i(0x03,2,r(a[0]),b,o)]
        elif op=='sw': o,b=mem(a[1]); ws=[enc_s(2,b,r(a[0]),o)]
        elif op in('beq','bne'): ws=[enc_b(0 if op=='beq' else 1,r(a[0]),r(a[1]),labels[a[2]]-pc)]
        elif op=='j': ws=[enc_j(0,labels[a[0]]-pc)]
        else: raise ValueError(op)
        for i,w in enumerate(ws):
            out.append(w); listing.append((pc+4*i,w,raw if i==0 else ''))
    return out,listing,labels

def sx(v,b): return v-(1<<b) if v>>(b-1)&1 else v
def emulate(words,steps,mmio_r,mmio_w):
    x=[0]*32; pc=0
    for _ in range(steps):
        w=words[pc>>2]; op=w&0x7f; rd=(w>>7)&31; f3=(w>>12)&7; rs1=(w>>15)&31; rs2=(w>>20)&31
        npc=pc+4
        if op==0x37: x[rd]=w&0xfffff000
        elif op==0x13:
            imm=sx(w>>20,12)
            x[rd]={0:x[rs1]+imm,7:x[rs1]&imm,6:x[rs1]|imm,4:x[rs1]^imm}[f3]
        elif op==0x33:
            f7=w>>25
            if f3==0: x[rd]=x[rs1]-x[rs2] if f7 else x[rs1]+x[rs2]
            elif f3==1: x[rd]=x[rs1]<<(x[rs2]&31)
            elif f3==5: x[rd]=(x[rs1]&0xffffffff)>>(x[rs2]&31)
            elif f3==7: x[rd]=x[rs1]&x[rs2]
            elif f3==6: x[rd]=x[rs1]|x[rs2]
            elif f3==4: x[rd]=x[rs1]^x[rs2]
        elif op==0x03: x[rd]=mmio_r((x[rs1]+sx(w>>20,12))&0xffffffff)
        elif op==0x23:
            imm=sx(((w>>25)<<5)|((w>>7)&31),12); mmio_w((x[rs1]+imm)&0xffffffff,x[rs2]&0xffffffff)
        elif op==0x63:
            imm=sx((((w>>31)&1)<<12)|(((w>>7)&1)<<11)|(((w>>25)&0x3f)<<5)|(((w>>8)&0xf)<<1),13)
            t=(x[rs1]&0xffffffff)==(x[rs2]&0xffffffff)
            if (f3==0 and t) or (f3==1 and not t): npc=pc+imm
        elif op==0x6f:
            imm=sx((((w>>31)&1)<<20)|(((w>>12)&0xff)<<12)|(((w>>20)&1)<<11)|(((w>>21)&0x3ff)<<1),21)
            if rd: x[rd]=pc+4
            npc=pc+imm
        else: raise RuntimeError(f"illegal {w:08x} @ {pc:x}")
        x=[v&0xffffffff for v in x]; x[0]=0; pc=npc

SRC='''
# ---------------- firmware UAS: tampilkan angka 12345678 di TM1638 ----------------
# Peta alamat: ROM 0x0000_0000, RAM 0x0001_0000, GPIO 0x0002_0000, TM1638 0x0003_0000
start:
    lui  s0, 0x20            # s0 = GPIO base   0x0002_0000
    lui  s1, 0x30            # s1 = TM1638 base 0x0003_0000
    li   s2, 0x12345678      # s2 = angka yang ditampilkan (1 nibble = 1 digit)
    li   s3, 0               # s3 = status kedip LED merah
main_loop:
    sw   s2, 0(s1)           # TM1638 DISPLAY <- 12345678
    xori s3, s3, 1           # balik status kedip (tanda CPU berjalan)
    ori  t0, s3, 0x0C        # bit2,bit3 = 1 -> LED hijau & biru mati (aktif LOW)
    sw   t0, 0(s0)           # GPIO_DATA <- pola LED
    li   t0, DELAY           # tunda
delay_loop:
    addi t0, t0, -1
    bne  t0, zero, delay_loop
    j    main_loop
'''

def build(delay):
    return assemble(SRC.replace('DELAY',str(delay)))


DELAY_BOARD = 300000   # ~0,5 detik per kedip LED merah pada clock 12 MHz (perkiraan)
DELAY_SIM   = 600      # pendek supaya kedip LED terlihat dalam simulasi
MEM_DEPTH   = 1024     # sama dengan MEM_DEPTH di axi4_lite_rom.v

def write_hex(path, words):
    words = words + [0] * (MEM_DEPTH - len(words))
    with open(path, 'w') as f:
        for w in words:
            f.write(f"{w:08x}\n")

if __name__ == '__main__':
    import os
    here = os.path.dirname(os.path.abspath(__file__))
    outdir = os.path.join(here, '..', 'rtl', 'soc_picorv32', 'peripherals')

    # --- uji di emulator ---
    words, listing, _ = build(5)
    disp = []; gpio = []
    def rd(a):
        raise RuntimeError(f"baca alamat tak terduga {a:#x}")
    def wr(a, v):
        if a == 0x30000: disp.append(v)
        elif a == 0x20000: gpio.append(v)
        else: raise RuntimeError(f"tulis ke alamat tak dikenal {a:#x}")
    emulate(words + [0] * 8, 2000, rd, wr)
    assert disp and all(v == 0x12345678 for v in disp), "isi DISPLAY salah"
    assert [g & 1 for g in gpio[:4]] == [1, 0, 1, 0], "LED merah tidak berkedip"
    print(f"Uji emulator OK: DISPLAY = {disp[0]:08x} ({len(disp)} kali ditulis), LED merah berkedip")

    for name, delay in (("firmware.hex", DELAY_BOARD), ("firmware_sim.hex", DELAY_SIM)):
        w, lst, _ = build(delay)
        write_hex(os.path.join(outdir, name), w)
        print(f"Ditulis: {name} ({len(w)} instruksi, DELAY={delay})")
        if name == "firmware.hex":
            with open(os.path.join(here, "firmware.lst"), "w") as f:
                f.write("# alamat   kode mesin   assembly\n")
                for pc, word, txt in lst:
                    f.write(f"{pc:08x}   {word:08x}     {txt}\n")
