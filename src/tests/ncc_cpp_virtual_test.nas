.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,@c_src
CALL @ncc_compile
CALL @ncc_run
HALT
c_src:
.str "extern \"C\" int printf(const char*,...);\nclass Animal {\npublic:\n  int base;\n  Animal(): base(1) {}\n  virtual int speak(int k){ return base + k; }\n  virtual int id(){ return 1; }\n  int plain(){ return base + 50; }\n};\nclass Dog : public Animal {\npublic:\n  int extra;\n  Dog(): extra(2) {}\n  int speak(int k){ return base + extra + k * 10; }\n  int id(){ return 2; }\n  virtual int bark(){ return extra * 7; }\n};\nclass Cat : public Animal {\npublic:\n  int lives;\n  Cat(): lives(9) {}\n  int speak(int k){ return lives + k; }\n};\nclass Shape {\npublic:\n  virtual int sides(){ return 0; }\n  virtual int tag(){ return 3; }\n};\nclass Triangle : public Shape {\npublic:\n  int sides(){ return 3; }\n};\nclass PB {\npublic:\n  int a;\n  PB(): a(4) {}\n  int geta(){ return a; }\n};\nclass PD : public PB {\npublic:\n  int b;\n  PD(): b(5) {}\n  virtual int val(){ return a + b; }\n};\nclass PDD : public PD {\npublic:\n  int c;\n  PDD(): c(6) {}\n  int val(){ return a + b + c; }\n};\nint call_animal(Animal* a, int k){ return a->speak(k); }\nint call_ref(Animal& a, int k){ return a.speak(k); }\nint call_pd(PD* p){ return p->val(); }\nAnimal ga;\nDog gd;\nShape gs;\nint main(){\n  Animal a; Dog d; Cat c;\n  Animal* pa = &a; Animal* pd = &d; Animal* pc = &c;\n  printf(\"%d %d %d %d\\n\", a.speak(1), d.speak(1), c.speak(1), pa->speak(2));\n  printf(\"%d %d %d %d\\n\", pd->speak(3), pc->speak(4), call_animal(&d, 5), call_ref(c, 6));\n  printf(\"%d %d %d %d %d\\n\", pd->id(), pc->id(), a.id(), pd->plain(), d.bark());\n  Shape s; Triangle t; Shape* sp = &t;\n  printf(\"%d %d %d %d %d\\n\", s.sides(), t.sides(), sp->sides(), sp->tag(), gs.sides());\n  PD d1; PDD d2; PD* pdp = &d2; PB* pb = &d1;\n  printf(\"%d %d %d %d %d\\n\", d1.val(), pdp->val(), call_pd(&d2), pb->geta(), d2.a);\n  printf(\"%d %d\\n\", ga.id(), gd.speak(2));\n  return 0;\n}\n"
