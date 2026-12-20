"""Tiny Java .class dumper: constants of fields (ConstantValue) and a compact bytecode listing per method."""
import struct
import sys

OPS = {0x00: "nop", 0x01: "aconst_null", 0x02: "iconst_m1", 0x03: "iconst_0", 0x04: "iconst_1", 0x05: "iconst_2",
       0x06: "iconst_3", 0x07: "iconst_4", 0x08: "iconst_5", 0x10: "bipush", 0x11: "sipush", 0x12: "ldc",
       0x13: "ldc_w", 0x14: "ldc2_w", 0x15: "iload", 0x19: "aload", 0x1a: "iload_0", 0x1b: "iload_1",
       0x1c: "iload_2", 0x1d: "iload_3", 0x2a: "aload_0", 0x2b: "aload_1", 0x2c: "aload_2", 0x2d: "aload_3",
       0x2e: "iaload", 0x33: "baload", 0x36: "istore", 0x3a: "astore", 0x3b: "istore_0", 0x3c: "istore_1",
       0x3d: "istore_2", 0x3e: "istore_3", 0x4b: "astore_0", 0x4c: "astore_1", 0x4d: "astore_2", 0x4e: "astore_3",
       0x54: "bastore", 0x57: "pop", 0x59: "dup", 0x60: "iadd", 0x64: "isub", 0x68: "imul", 0x7e: "iand",
       0x80: "ior", 0x82: "ixor", 0x78: "ishl", 0x7a: "ishr", 0x7c: "iushr", 0x84: "iinc", 0x91: "i2b",
       0x99: "ifeq", 0x9a: "ifne", 0x9b: "iflt", 0x9c: "ifge", 0x9d: "ifgt", 0x9e: "ifle", 0x9f: "if_icmpeq",
       0xa0: "if_icmpne", 0xa1: "if_icmplt", 0xa2: "if_icmpge", 0xa3: "if_icmpgt", 0xa4: "if_icmple",
       0xa5: "if_acmpeq", 0xa6: "if_acmpne", 0xa7: "goto", 0xac: "ireturn", 0xb1: "return", 0xb2: "getstatic",
       0xb3: "putstatic", 0xb4: "getfield", 0xb5: "putfield", 0xb6: "invokevirtual", 0xb7: "invokespecial",
       0xb8: "invokestatic", 0xb9: "invokeinterface", 0xba: "invokedynamic", 0xbb: "new", 0xbc: "newarray",
       0xbd: "anewarray", 0xbe: "arraylength", 0xbf: "athrow", 0xc0: "checkcast", 0xc1: "instanceof",
       0xc6: "ifnull", 0xc7: "ifnonnull"}


def oplen(op):
    if op in (0x10, 0x12, 0xbc) or 0x15 <= op <= 0x19 or 0x36 <= op <= 0x3a or op == 0xa9:
        return 1
    if op in (0x11, 0x13, 0x14, 0x84) or 0x99 <= op <= 0xa8 or 0xb2 <= op <= 0xb8 or op in (0xbb, 0xbd, 0xc0, 0xc1, 0xc6, 0xc7):
        return 2
    if op in (0xb9, 0xba, 0xc8, 0xc9):
        return 4 if op != 0xb9 else 4
    if op == 0xc5:
        return 3
    return 0


class Cls:
    def __init__(self, data):
        self.d = data
        self.p = 8
        n = self.u2()
        self.cp = [None] * n
        i = 1
        while i < n:
            t = self.u1()
            if t == 1:
                ln = self.u2()
                self.cp[i] = ("utf8", self.d[self.p:self.p + ln].decode("utf-8", "replace"))
                self.p += ln
            elif t in (3, 4):
                v = self.d[self.p:self.p + 4]
                self.cp[i] = ("int" if t == 3 else "float", struct.unpack(">i" if t == 3 else ">f", v)[0])
                self.p += 4
            elif t in (5, 6):
                v = self.d[self.p:self.p + 8]
                self.cp[i] = ("long" if t == 5 else "double", struct.unpack(">q" if t == 5 else ">d", v)[0])
                self.p += 8
                i += 1
            elif t in (7, 8, 16, 19, 20):
                self.cp[i] = ({7: "class", 8: "string", 16: "mtype", 19: "module", 20: "package"}[t], self.u2())
            elif t in (9, 10, 11, 12, 17, 18):
                a, b = self.u2(), self.u2()
                self.cp[i] = ({9: "field", 10: "method", 11: "imethod", 12: "nat", 17: "dyn", 18: "indy"}[t], a, b)
            elif t == 15:
                self.cp[i] = ("mhandle", self.u1(), self.u2())
            i += 1
        self.p += 6  # access, this, super
        for _ in range(self.u2()):
            self.p += 2
        self.fields = [self.member() for _ in range(self.u2())]
        self.methods = [self.member() for _ in range(self.u2())]

    def u1(self):
        v = self.d[self.p]
        self.p += 1
        return v

    def u2(self):
        v = struct.unpack(">H", self.d[self.p:self.p + 2])[0]
        self.p += 2
        return v

    def u4(self):
        v = struct.unpack(">I", self.d[self.p:self.p + 4])[0]
        self.p += 4
        return v

    def utf(self, i):
        return self.cp[i][1]

    def member(self):
        self.p += 2
        name, desc = self.utf(self.u2()), self.utf(self.u2())
        attrs = {}
        for _ in range(self.u2()):
            an = self.utf(self.u2())
            ln = self.u4()
            attrs[an] = self.d[self.p:self.p + ln]
            self.p += ln
        return name, desc, attrs

    def ref(self, i):
        e = self.cp[i]
        if e[0] in ("field", "method", "imethod"):
            cls = self.utf(self.cp[e[1]][1])
            nat = self.cp[e[2]]
            return "%s.%s" % (cls.split("/")[-1], self.utf(nat[1]))
        if e[0] == "class":
            return self.utf(e[1])
        if e[0] == "string":
            return repr(self.utf(e[1]))
        if e[0] in ("int", "float", "long", "double"):
            return str(e[1])
        return str(e)

    def const_of(self, attr):
        idx = struct.unpack(">H", attr)[0]
        return self.ref(idx)

    def disasm(self, code):
        out, pc = [], 0
        while pc < len(code):
            op = code[pc]
            name = OPS.get(op, "op_%02x" % op)
            ln = oplen(op)
            if op in (0xaa, 0xab):
                q = pc + 1
                q += (4 - q % 4) % 4
                default = struct.unpack(">i", code[q:q + 4])[0]
                q += 4
                cases = []
                if op == 0xaa:
                    lo, hi = struct.unpack(">ii", code[q:q + 8])
                    q += 8
                    for k in range(lo, hi + 1):
                        cases.append((k, pc + struct.unpack(">i", code[q:q + 4])[0]))
                        q += 4
                else:
                    npairs = struct.unpack(">i", code[q:q + 4])[0]
                    q += 4
                    for _ in range(npairs):
                        k, off = struct.unpack(">ii", code[q:q + 8])
                        cases.append((k, pc + off))
                        q += 8
                out.append("%4d %s default->%d cases %s" % (pc, "tableswitch" if op == 0xaa else "lookupswitch",
                                                          pc + default, cases))
                pc = q
                continue
            arg = code[pc + 1:pc + 1 + ln]
            txt = ""
            if op == 0x10:
                txt = str(struct.unpack(">b", arg)[0])
                v = struct.unpack(">b", arg)[0]
                txt += "  (0x%02X)" % (v & 0xFF)
            elif op == 0x11:
                txt = str(struct.unpack(">h", arg)[0])
            elif op == 0x12:
                txt = self.ref(arg[0])
            elif op in (0x13, 0x14, 0xb2, 0xb3, 0xb4, 0xb5, 0xb6, 0xb7, 0xb8, 0xb9, 0xbb, 0xbd, 0xc0, 0xc1):
                txt = self.ref(struct.unpack(">H", arg[:2])[0])
            elif ln:
                txt = arg.hex()
            out.append("%4d %s %s" % (pc, name, txt))
            pc += 1 + ln
        return out


def main():
    c = Cls(open(sys.argv[1], "rb").read())
    want = sys.argv[2:]
    print("== fields with constant values")
    for name, desc, attrs in c.fields:
        if "ConstantValue" in attrs:
            print("  %s %s = %s" % (desc, name, c.const_of(attrs["ConstantValue"])))
    for name, desc, attrs in c.methods:
        if want and name not in want:
            continue
        code = attrs.get("Code")
        if not code:
            continue
        ml = struct.unpack(">I", code[4:8])[0]
        print("\n== method %s%s (%d bytes)" % (name, desc, ml))
        print("\n".join(c.disasm(code[8:8 + ml])))


main()
