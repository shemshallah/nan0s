# C++ on NaN native (start)

Status: **seed landed**.  The NaN-native compiler `src/lib/ncc.nas` is still a
C compiler; this note records the first C++ compatibility slice and the agreed
order for the rest of the P1 C++17 track.

## What already works

- `//` line comments and `/* ... */` block comments.
- `bool`, `true`, `false` via the existing `stdbool`-style typedef/enum.
- `nullptr` as a zero enum constant.
- `constexpr` as a `const` declaration specifier.
- `extern "C"` declaration prefix.
- C++ spellings of `static_assert`, `alignof`, `alignas` and `thread_local`
  map to the existing C11 keyword semantics.
- `tools/ncc_cpp_gate.sh` compiles and runs:

      extern "C" int putchar(int);
      constexpr int N=3;
      static_assert(N==3, "N");
      alignas(4) int a=1;
      int main(){ bool ok=true; int *p=nullptr; ... putchar('A'+i); }

  and requires the exact serial `ABC`.

- **Trigraph translation policy** (`tools/ncc_trigraph_gate.sh`): nan0s does
  not translate the nine C trigraph sequences (`??=`, `??/`, `??'`, `??(`,
  `??)`, `??!`, `??<`, `??>`, `??-`) before lexing or preprocessing, matching
  default clang/gcc C17 and C++17 behavior (C++17 removed trigraphs and C17
  hosts require an explicit translation option).  `?` remains an ordinary
  punctuator, so trigraph-shaped bytes are preserved verbatim inside
  ordinary/u8/raw string literals, macro replacement text and comments, and
  `??/` never splices lines or alters comment termination.  Positive covers
  string/u8/raw literals, object-like macro expansion, line and block
  comments, sizeof and arithmetic with host clang++/g++ C++17 parity and
  native x86-64; 10 negatives use trigraph spellings where translation would
  form valid punctuation/operators (`??(`, `??)`, `??!`, `??=`, `??/`, `??'`,
  `??<`, `??>`, `??-`), rejected without translation by both hosts and by
  nan0s (`!C0018`/`!C0007`/`!C001E`).  Limits: no optional trigraph
  translation mode is provided; no new scratch words or code paths.

## What else works

- **References** (`tools/ncc_cpp_ref_gate.sh`, oracle + native x86-64):
  `T&` locals, globals and parameters (new `TY_REF` type kind, storage is a
  pointer pair), binding at declaration, implicit dereference on use,
  passing a plain lvalue or a reference to a reference parameter, `&ref`,
  reference-to-pointer (`T*&`), and `sizeof(ref) == sizeof(base)`.
  References must be initialized (error 87) and cannot bind temporaries
  (errors 84/85); returning a reference returns its address pair and a
  reference-returning call is an lvalue (used by `operator=` returning
  `*this`).  Reference data members are supported
  (`tools/ncc_cpp_refmember_gate.sh`): initialized through constructor
  initializer lists or default member initializers (including from globals,
  members and reference-returning calls), automatically dereferenced for
  `obj.r`, `ptr->r` and bare member access, with rvalue binding rejected
  (`!C0054`); constructor reference parameters are bound by address as
  well.  Arrays of references remain unsupported.
- **Non-virtual inheritance** (`tools/ncc_cpp_inherit_gate.sh`):
  `class D : public B { ... }` / `struct D : B { ... }` lay out the base
  subobject at offset 0 and derived members after it, including multi-level
  chains.  Inherited data and methods resolve through the base chain
  (including inherited methods called via `obj.m()`, `ptr->m()`, bare names
  and inherited data through `obj.x`), with public/protected/private access
  enforced relative to the declaring base.  Base default construction runs
  before derived members and base destruction runs after derived members,
  recursively for implicit and user constructors/destructors, locals,
  globals and arrays.  Derived-to-base pointer/reference conversions work
  for the offset-0 base (`Base* p = &d`, `Base& r = d`, passing to
  functions taking `Base*`/`Base&`).  Explicit base-constructor arguments
  work anywhere in the mem-initializer list in either `Base(args)` or
  `Base{args}` form (`tools/ncc_cpp_baseinit_gate.sh`): the list is scanned
  for the base initializer, base construction and argument evaluation run
  before derived default and explicit member initializers regardless of
  textual position, and the base item is skipped while walking member
  initializers (inline constructors also skip braced mem-initializers during
  deferral).  Base-specifier access is enforced for inherited data/method
  lookup (`tools/ncc_cpp_baseacc_gate.sh`): public, protected and private
  inheritance compose across multi-level chains, `class` defaults to
  private and `struct` to public base inheritance, and protected/private
  member/method accesses are checked against the effective owner class.
  Derived-to-base pointer/reference conversion access is enforced
  (`tools/ncc_cpp_baseconv_gate.sh`): public base paths convert freely,
  protected/private base paths are permitted only in deriving-class member
  contexts, friends, or protected derived contexts as appropriate, and
  inaccessible pointer casts, reference bindings/arguments/returns and
  constructor reference arguments fail with `!C0058`.
  Multiple non-virtual base classes (`tools/ncc_cpp_multi_gate.sh`) are laid
  out in declaration order (first base at offset 0, later bases aligned
  after it, derived members after all bases).  Inherited data/method lookup
  searches all direct/indirect bases, member offsets accumulate base
  offsets, calls to inherited base methods adjust `this` to the declaring
  base subobject, base construction/destruction and explicit base
  mem-initializers follow declaration order, and derived-to-base pointer/
  reference conversions add the base subobject offset.  Ambiguous member or
  method names across bases fail with `!C005B`.  Polymorphic multiple
  inheritance (`tools/ncc_cpp_polymulti_gate.sh`) supports a single primary
  polymorphic base as the first base plus non-polymorphic mixins, or derived
  virtual methods over non-polymorphic mixin bases (vptr placed after the
  bases); virtual dispatch/overrides, virtual destructor `delete` through the
  primary base, mixin method `this` adjustment, `dynamic_cast` and
  non-zero-vptr derived virtual dispatch work.  Multiple polymorphic bases or
  a polymorphic non-primary base are rejected with `!C005C`.  Member pointers
  of a base class applied to derived objects (`tools/ncc_cpp_mpbase_gate.sh`)
  adjust the receiver/object address by the base subobject offset for both
  member-function-pointer calls and data member pointer accesses (including
  reference parameters).  Limits: multiple polymorphic bases, virtual
  inheritance and non-primary polymorphic bases remain for later slices.
- **Virtual dispatch** (`tools/ncc_cpp_virtual_gate.sh`): `virtual` method
  declarations/definitions on top-level classes and automatic override
  detection in derived classes (with or without repeating `virtual`) select
  per-hierarchy vtable slots by raw method name and exact parameter signature
  with identical or covariant pointer/reference return types.  Polymorphic
  classes carry a vptr/vtable-id slot initialized by user and implicit
  constructors (objects, globals, implicit `Shape`-style
  base classes, and derived classes whose non-polymorphic base remains at
  offset 0).  Virtual calls through `obj.m()`, `ptr->m()` and references
  dispatch through the runtime vtable-symbol row while preserving argument
  and return ABIs; inherited non-virtual methods remain direct calls.
  Private virtual method access is still rejected (`!C0058`).  Pure virtual
  `= 0` declarations (`tools/ncc_cpp_virt2_gate.sh`) occupy vtable slots and
  dispatch to derived overrides; `override` specifiers are validated against
  a matching base virtual method and overriding a `final` virtual method is
  rejected (`!C0059`).  Virtual destructors
  (`tools/ncc_cpp_virt3_gate.sh`) take vtable slots, derived destructors
  override them, and scalar `delete Base*` dispatches through the vtable
  before freeing; abstract classes with unoverridden pure slots are rejected
  at local/global/new object construction with `!C005A` while base
  subobject construction remains allowed.  Covariant return types
  (`tools/ncc_cpp_covret_gate.sh`) let a derived override return a
  pointer/reference to a class derived from the base method's return class
  while keeping the same vtable slot and exact parameters; invalid covariant
  overrides are rejected (`!C0059`).  Implicit derived destructors
  (`tools/ncc_cpp_virt4_gate.sh`) are synthesized for polymorphic classes
  without a user destructor, override virtual base destructor slots, destroy
  class-typed members in reverse order and then the base subobject; virtual
  `delete[]` dispatches each array element through its vtable slot at the
  correct user-pointer offset before freeing the raw block.  Limits: multiple
  polymorphic bases and virtual inheritance remain unsupported
  (pointer/reference `dynamic_cast`, `typeid` and the contextual
  `std::type_info` API work).
- **Data member pointers** (`tools/ncc_cpp_memptr_gate.sh`):
  `T C::*` declarations work for locals, globals, arrays, parameters and
  class member defaults; `&C::member` produces a member offset (and
  `&C::static_data` a static data address), and `obj.*pm` / `ptr->*pm`
  yield lvalues that can be read, written and passed around.  Missing
  members (`!C0048`), private access (`!C0058`) and non-member-pointer
  operands (`!C0044`) are rejected; gated on native x86-64.
- **Member function pointers** (`tools/ncc_cpp_mfunc_gate.sh`):
  `Ret (C::*pm)(args)` declarations work for locals, globals and function
  parameters; `&C::method` takes a non-static method pointer, and
  `(obj.*pm)(args)` / `(ptr->*pm)(args)` call through the bound object via
  runtime method-symbol dispatch while preserving the hidden `this` pair.
  Virtual methods called through member pointers
  (`tools/ncc_cpp_vmfunc_gate.sh`) inspect the runtime method symbol's
  virtual bit and dispatch through the receiver vtable slot (honoring
  multi-level overrides, runtime pointer reassignment and non-polymorphic
  base vptr offsets), while non-virtual methods call directly.  Private
  methods (`!C0058`), missing methods (`!C0048`) and non-member pointer
  operands (`!C0044`) are rejected; gated on native x86-64.  Applying a
  base member pointer to a derived object (`tools/ncc_cpp_mpbase_gate.sh`)
  adds the base subobject offset between the object expression class and the
  member pointer class before invoking the method, including non-primary
  bases of multiple-inheritance objects.
  Taking addresses of overloaded and static methods
  (`tools/ncc_cpp_mfover_gate.sh`) resolves the selected overload against
  the expected member-function-pointer or function-pointer target type in
  declarations, assignments, returns and free-function/function-pointer
  call arguments (by staticness and exact return/parameter signature), while
  `&C::static_method` produces an ordinary function-pointer value callable
  through function-pointer variables and parameters.  Mismatched
  signatures/staticness (`!C0048`) and inaccessible selected overloads
  (`!C0058`) are rejected.  Nested function-pointer parameter type arrays
  and ordinary function-pointer variable storage sizes are fixed to keep
  signatures and adjacent locals intact.  Explicit `static_cast`,
  `reinterpret_cast`, `const_cast`, `dynamic_cast` and C-style casts to
  abstract function pointer (`Ret (*)(args)`) or member-function pointer
  (`Ret (C::*)(args)`)
  type-ids supply the expected target type for `&Class::overloaded`
  resolution (`tools/ncc_cpp_mfcast_gate.sh`), with mismatched signatures
  (`!C0048`) and private selected overloads (`!C0058`) rejected.

- **User-defined conversion operators** (`tools/ncc_cpp_convop_gate.sh`,
  `tools/ncc_cpp_convop2_gate.sh`):
  inline `operator T()` members are registered under synthetic `cv<type>`
  method names and applied when a class expression converts to a non-class
  target in copy-initialization, assignment, function/constructor arguments
  and returns.  Inherited and multiple-base conversion operators adjust
  `this` to the declaring base subobject, virtual conversion operators
  dispatch through the vtable, and private conversion operators are rejected
  (`!C0058`).  Out-of-line `Class::operator T(){}` definitions link to the
  synthetic class method symbol, including virtual conversion operators that
  inherit the prototype's virtual marker and slot, and `explicit operator T()`
  members are marked through deferred class replay: in implicit contexts an
  exact explicit candidate is skipped in favour of a viable implicit
  conversion operator (falling back to `!C005D` when the explicit operator
  would be required), while C-style casts and `static_cast`/
  `reinterpret_cast`/`const_cast` allow the explicit conversion.  `explicit`
  is also accepted on
  constructors (enforcement is covered by the conversion-constructor gate
  below).  When no exact conversion operator matches the target type, a
  chained conversion scans builtin conversion-operator result types in the
  class/base hierarchy, selects the best standard-convertible result via
  overload scoring (skipping explicit operators in implicit contexts), emits
  the operator call and applies the following standard conversion
  (`tools/ncc_cpp_convchain_gate.sh`).  Conversion operators to class types
  (`operator B()`, `tools/ncc_cpp_convclass_gate.sh`) are selected in
  copy-initialization, assignment, by-value arguments and return conversions,
  exposing the operator call result as a class temporary address.
  Reference-returning conversion operators (`operator T&()`,
  `tools/ncc_cpp_convrefop_gate.sh`) bind the returned referent in
  local/global reference initialization, free-function and method reference
  arguments, reference-returning functions/methods, constructor reference
  members and value conversions; method reference parameters reparse and bind
  address pairs for ordinary scalar lvalues as well.  Limits: ambiguous
  multiple conversion-operator candidates in implicit conversion selection
  remain.

- **Conversion constructors** (`tools/ncc_cpp_convctor_gate.sh`): implicit
  one-argument constructors `T(S)` convert non-class sources (ints, doubles,
  pointers) in local/global copy-initialization, class assignment through
  implicit aggregate copy or a user `operator=` (a temporary is constructed
  and passed), and by-value free-function arguments.  The temporary object is
  allocated in the current frame inside functions or in the global arena for
  file-scope initializers and constructed through the normal constructor call
  ABI; copy-constructor lookup distinguishes same-class copy construction
  from conversion-constructor initialization.  One-parameter reference
  conversion constructors bind the converted source value through the
  temporary's scratch storage, and method-call arguments whose non-reference
  parameter type differs from the argument type are reparsed against the
  selected method's parameter types and converted through `px_cast_stack`
  (supporting conversion constructors, scalar standard conversions and
  user-defined conversion operators, including multi-argument methods).
  Flat class-array brace initializers (`T arr[2] = {a, b};`, local and
  global) apply conversion constructors to scalar elements, classes with
  constructors are excluded from flat-aggregate brace elision, and nested
  per-element braced initializers (`T arr[2] = {{args}, ...};`, local and
  global) call the matching user constructor (default empty braces,
  one-argument or multi-argument).  When a conversion constructor takes a
  reference parameter and the source expression is an lvalue, the temporary
  is constructed with the original lvalue address pair so non-const
  mutations propagate back across local copy-initialization, class
  assignment (including user `operator=`), free-function, function-pointer
  and method by-value arguments, local/global flat class-array elements,
  aggregate member and nested braced member initializers, file-scope dynamic
  initializers, out-of-line static data member initializers and
  return-statement conversions (`tools/ncc_cpp_convmut_gate.sh`).
  `explicit` constructors still work in direct initialization and fail
  implicit conversions and nested copy-list initialization with `!C005D`.
  Limits: chained conversions remain.

- **Scalar standard-conversion overload ranking**
  (`tools/ncc_cpp_overload_gate.sh`): `ty_match_score` ranks overload
  candidates with exact matches (100) above same-ABI family conversions (50)
  above scalar arithmetic standard conversions (40, covering integer, long
  long, float/double, bool and enum kinds), and applies this ranking in
  free-function, method and constructor lookup.  Standard conversion
  candidates therefore beat user-defined conversion-constructor candidates
  independent of declaration order, exact `double`/`int` overloads select the
  exact match, and reference identity binding outranks scalar conversion
  candidates.  Limits: finer promotion/narrowing sub-ranks remain
  (conversion-operator sequence ranking landed in the next item;
  conversion-constructor acceptance and ambiguous overload diagnostics landed
  in a later item).

- **Conversion-operator overload ranking**
  (`tools/ncc_cpp_convrank_gate.sh`): `ty_match_score` calls
  `ty_convop_score` for class arguments to rank implicit conversion-operator
  sequences below standard conversions (30 exact result match, 20 same-ABI
  family conversion, 10 scalar standard conversion) across value- and
  reference-returning builtin conversion operators.  Free-function and
  method overload selection therefore prefers an operator whose result needs
  no further conversion (for example `operator int()` with `int` versus
  `double` parameters), exact class-parameter matches outrank
  conversion-operator candidates, and selection is independent of
  declaration order.  Limits: finer user-defined conversion sequence
  sub-ranks remain (ambiguous overload diagnostics landed in a later item).

- **Conversion operators in expression operators**
  (`tools/ncc_cpp_opconv_gate.sh`): `px_op_convert_class` detects class
  operands in unary and binary operator parsing, scans implicit value and
  reference conversion operators (saving/restoring the parser token) and
  emits the selected conversion before built-in operator processing.  Covered
  unary operators are `+ - ! ~`; covered binary operators are
  `+ - * / % << >> & | ^`, comparisons and `&&`/`||`, including left- and
  right-hand class operands, reference-returning conversion operators and
  mixed `int`/`double` operands.  Limits: joint member/free operator overload
  ranking and class/multi-word right-hand operands remain (multiple
  conversion-operator ambiguity diagnostics for built-in scalar operators
  landed in a later slice).

- **Member binary operator overloading** (`tools/ncc_cpp_opover_gate.sh`):
  `p_opname` maps the punctuator after `operator` to canonical binary ids
  and `op_token_set` synthesizes a collision-free 3-byte method name
  (`op` + encoded id), supporting inline and out-of-line
  `Class::operator+ - * / % << >> & | ^ < > <= >= == !=(...)` definitions.
  `try_overload_binop` at the top of `p_binop` looks up the member operator on
  a class left operand with a one-word scalar right operand (`int`, `float`,
  `enum`, `bool`), emits hidden-`this` plus argument call IR and applies
  `p_set_call_result` (including class-returning operator temporaries with
  destructor cleanup).  Works in chained/precedence expressions, inherited
  operators and functional-cast temporary receivers; conversion-operator
  fallback still applies when no member operator exists.  Limits: class/
  multi-word RHS operands and joint member/free overload ranking remain (unary
  member operators, typed operator overload selection, compound-assignment
  member operators, increment/decrement/unary-* operators and non-member/friend
  operator functions landed in later items).

- **Unary member operators and typed operator selection**
  (`tools/ncc_cpp_opunary_gate.sh`): inline and out-of-line unary member
  `operator+ - ! ~` dispatch through the same synthetic operator names;
  unary `+`/`-` share canonical ids with binary `+`/`-` while `!`/`~` use
  `OP_UNOT`/`OP_UBITNOT`.  `op_lookup_method` resolves member operators with
  `sym_method_lookup_typed` using argument types and arity (so unary and
  binary `operator+`/`operator-` overloads coexist and `int`/`float` RHS
  overloads select by argument type), recursively searches the base graph
  while preserving the original receiver class for hidden-`this` adjustment
  (including multiple inheritance with non-zero base offsets), rejects static
  methods and enforces member access (`!C0058`), and applies
  `p_set_call_result` so class-returning unary temporaries clean up.
  Limits: class/multi-word RHS operands remain (increment/decrement, unary
  `*`, non-member/friend operators, `operator->`/unary `operator&`, logical
  `&&`/`||` and binary operator scalar argument conversions landed in later
  items).

- **Compound-assignment member operators**
  (`tools/ncc_cpp_opassign_gate.sh`): `p_opname` maps compound punctuators
  `+= -= *= /= %= <<= >>= &= |= ^=` to canonical method ids
  `OP_ADDEQ..OP_XOREQ` (19..28, distinct from binary operator names),
  supporting inline and out-of-line definitions.  In `p_assign`, a class LHS
  compound assignment widens the lvalue address to a hidden-`this` pair,
  parses the one-word scalar RHS, saves it in a frame temp, performs typed
  method lookup (`op_lookup_method`) requiring the selected parameter type to
  match the RHS type (so `int`/`float` overloads select by type), adjusts
  inherited/multiple-base `this` through `W_MT_LOOKUP`/`W_MT_SCAN`, and emits
  the member call with `p_set_call_result`: reference results remain lvalues,
  scalar results are rvalues, class-by-value results register runtime
  temporary cleanup, and private/missing operators are rejected
  (`!C0058`/`!C0045`).  Limits: class/multi-word RHS operands remain
  (increment/decrement, unary `*`, non-member/friend operators,
  `operator->`/unary `operator&`, non-member compound/postfix, logical `&&`/`||`
  and binary/compound operator scalar argument conversions landed in later
  items).

- **Increment/decrement and unary dereference operators**
  (`tools/ncc_cpp_opinc_gate.sh`): `p_opname` maps `++`/`--` to canonical
  `OP_INC`/`OP_DEC` ids shared by prefix `operator++()`/`operator--()` and
  postfix `operator++(int)`/`operator--(int)` definitions (inline and
  out-of-line).  Prefix `pu_incdec` and postfix `pxf_go` detect class operands
  and use typed member lookup by arity: prefix calls the zero-argument
  operator with a hidden-this pair, while postfix prepares an `int` argument
  type row, supplies the dummy zero argument and adjusts inherited/multiple
  base `this`; both return through `p_set_call_result` (reference lvalues,
  scalar values and class-by-value temporaries cleaned up).  Unary `*` on
  class operands looks up a zero-argument member `operator*()` before pointer
  dereference, coexisting with binary `operator*(int)` by typed arity
  selection and supporting reference-returning lvalues.  Built-in scalar
  `++`/`--` and pointer dereference paths are unchanged; private operators
  reject with `!C0058`.  Limits: class/multi-word operands remain
  (non-member/friend operators, `operator->`/unary `operator&`, non-member
  postfix/compound, logical `&&`/`||` and binary/compound operator scalar
  argument conversions landed in later items).

- **Non-member and friend operator functions**
  (`tools/ncc_cpp_opfree_gate.sh`): top-level `operator...` declarations and
  definitions are parsed by hooking `p_opname` into `p_decl_external`;
  `pss_friend_decl` also recognizes operator names, so inline friend
  definitions replay through the deferred friend path and friend prototypes
  pair with global definitions.  `op_token_set` computes a proper FNV hash for
  the synthetic operator name, allowing `sym_call_lookup_typed` to resolve
  free operator overloads.  `try_overload_binop` and `try_overload_unop` fall
  back to free operators when no matching member operator applies, supporting
  class+scalar, scalar+class, class+class and unary class operands.
  `op_free_arg_kind` validates selected parameter types and distinguishes
  reference parameters (passed as a 2-word pointer pair with a high zero word)
  from one-word by-value class/scalar parameters; the hooks reorder/widen stack
  operands with a frame temp, emit the free `I_CALL` with the total argument
  word count and apply `p_set_call_result` (class-returning free temporaries
  clean up; prototype/definition pairs and `int`/`float` overload selection
  work).  Member operators keep precedence over free candidates; private member
  access without friend is rejected (`!C0058`).  Limits: joint member/free
  overload ranking and free operators combined with conversion operators
  remain (non-member postfix/compound, logical `&&`/`||`, binary/compound
  operator scalar argument conversions/multi-word scalar parameter ABI and
  derived-to-base reference operator arguments landed in later items).

- **Arrow and address-of operators** (`tools/ncc_cpp_oparrow_gate.sh`):
  `p_opname` maps `->` to canonical `OP_ARROW` (31).  For class operands,
  `pxf_arrow` dispatches zero-argument member `operator->()` through
  `try_overload_unop` (inline, out-of-line or inherited) and repeats while the
  result remains a class type until a pointer result is obtained, then reuses
  the existing arrow member-access path; pointer operands and built-in member
  access are unchanged.  Unary `&` in `pu_addr_generic` tries member
  `operator&()` and free friend `operator&(Class&)` via `try_overload_unop`
  before falling back to built-in address-of, preserving `&Class::member`,
  plain `&obj` and function designator paths; private operators reject with
  `!C0058`.  Limits: chained class-valued `operator->` results are limited by
  existing class by-value return/copy support; joint member/free overload
  ranking and class/multi-word operands remain (non-member compound/postfix
  `++`/`--`, logical `&&`/`||`, binary/compound operator scalar argument
  conversions and derived-to-base reference operator arguments landed in
  later items).

- **Non-member postfix and compound-assignment operators**
  (`tools/ncc_cpp_opfree2_gate.sh`): class-lvalue postfix `++`/`--` falls back
  from member lookup to free `operator++(Class&, int)`/`operator--(Class&, int)`
  using the already-widened reference pair for the object plus a dummy zero
  `int` argument; `pxf_go` validates the selected free parameter kinds and
  emits the 3-word call, restoring the parser token afterwards.  Class-LHS
  compound assignments (`+= -= *= /= %= <<= >>= &= |= ^=`) fall back from
  member lookup to free `operator+=(Class&, scalar)` (and the other compound
  ids) using the widened reference pair plus the saved RHS temp; `p_assign`
  validates `(Class&, scalar)` parameters through `op_free_arg_kind`, supports
  `int`/`float` RHS overload selection, friend declarations and
  prototype/definition pairs, and applies `p_set_call_result` for
  reference/scalar/class results with temporary cleanup.  Limits: non-member
  compound operators require a class reference first parameter and one-word
  scalar RHS; joint member/free overload ranking, compound/postfix
  derived-to-base first-parameter references, multi-word/class RHS operands
  and free operators combined with conversion operators remain (logical
  `&&`/`||`, binary/compound operator scalar argument conversions and
  derived-to-base reference operator arguments for binary/unary operators
  landed in later items).

- **Logical operator overloads** (`tools/ncc_cpp_oplogic_gate.sh`):
  `p_opname` maps `&&`/`||` to canonical `OP_LAND` (32)/`OP_LOR` (33) ids for
  inline/out-of-line member and free operator definitions.  In `p_land`/`p_lor`,
  after emitting the left operand, class-struct LHS expressions check for a
  member operator via `mt_lookup` or a matching free operator via
  `op_free_exists` (first parameter accepts the class) before entering the
  short-circuit path; when an operator exists, the right operand is parsed
  normally (`p_bor`/`p_land` precedence) and `try_overload_binop` emits the
  member/free call, whose result continues the logical chain.  Overloaded
  forms evaluate both operands (no short-circuit), classes with only conversion
  operators fall back to the original short-circuit conversion path and
  unrelated-class free logical operators do not divert them; scalar `&&`/`||`
  short-circuiting is unchanged and private operators reject with `!C0058`.
  Limits: joint member/free overload ranking, class-valued operands and free
  operators combined with conversion operators remain (right-class logical
  overloads with scalar left, binary/compound operator scalar argument
  conversions, free binary/unary derived-to-base reference arguments,
  compound/postfix first-parameter derived-to-base refs and member class-RHS
  operators landed in later items).

- **Right-class logical operator overloads**
  (`tools/ncc_cpp_oplogicrhs_gate.sh`): for `&&`/`||` with a non-class
  arithmetic scalar LHS and a class RHS expression, `p_land`/`p_lor` trial
  parse the RHS using a bounded nested snapshot (`NCC_LANDSAVE`, 16 x 160
  words, `W_LAND_DEPTH`) that saves the lexer/token state plus `W_IRPC`,
  `W_LOCALB`, `W_GLOBP`, `W_STRP` and `W_TMPN`; after restoring state they
  call `op_free_exists2` to probe free functions with matching operator name,
  exact two-parameter signature and both parameters accepting the LHS/RHS
  types through `op_free_arg_conv` (derived-to-base RHS refs included,
  private inheritance rejects `!C0058`).  When found, the RHS is reparsed and
  dispatched through `try_overload_binop` with `OP_LAND`/`OP_LOR`, so both
  operands are evaluated and typed overload selection/argument conversions
  apply (including two-word `double`/`long long` LHS and non-zero
  multiple-inheritance RHS base offsets); chained and nested logical
  expressions work.  When no overload matches, the left type state is
  restored and the built-in short-circuit path runs unchanged, preserving
  conversion-only class fallback and scalar short-circuiting.  Limits: joint
  member/free overload ranking, class-LHS conversion-operator combinations and
  class-valued logical operands with member-only candidates remain.

- **Scalar conversions for operator arguments**
  (`tools/ncc_cpp_opconvarg_gate.sh`): `op_scalar_conv_ok` accepts standard
  arithmetic conversions from one-word scalar source types (`int`, `float`,
  `enum`, `bool`) to scalar parameter target types (`int`, `float`, `double`,
  `long long`, `bool`).  Member binary operators validate the selected
  parameter type through it, cast the saved RHS via `px_cast_stack` and derive
  the call argument word count from `mt_words` (supporting two-word `double`
  and `long long` parameters).  Free binary operators validate parameters via
  `op_free_arg_conv`, save both operand words into frame temps, rebuild each
  argument in parameter ABI form (reference pairs with high zero, by-value
  class address, or cast scalar argument), sum the argument words and emit
  `I_CALL` with `p_set_call_result`.  Member and free compound-assignment
  operators also validate RHS parameters through scalar conversion, cast the
  reloaded RHS via `px_cast_stack` and derive call words from `mt_words`
  (supporting two-word `double`/`long long` RHS parameters).
  `NCC_OPQSAVE`/`NCC_CTQSAVE`/`NCC_FOPARG` were moved into non-overlapping high
  scratch so conversion-constructor scoring during free overload lookup can no
  longer corrupt the saved operator token or argument-type table.  Limits:
  postfix/class-conversion operands, conversion-operator combinations and
  joint member/free overload ranking remain (two-word scalar source operands
  and two-word compound-assignment RHS operands landed in later items).

- **Derived-to-base reference operator arguments**
  (`tools/ncc_cpp_opbasearg_gate.sh`): `ty_match_score` accepts derived class
  values and references for base reference parameters with a standard
  conversion score, and `op_free_exists` uses `op_free_arg_conv` so class-aware
  logical operator detection also sees derived operands.  `op_free_arg_conv`
  accepts derived-to-base reference bindings after verifying inheritance and
  accessibility through `base_conv_check` (private inheritance rejects
  `!C0058`).  Free binary and unary operator call rebuilding computes the base
  subobject offset with `base_conv_offset` and applies it via
  `emit_pair_add_offset` to the reference pair low word, handling multiple
  inheritance with non-zero base offsets and derived operands on either side
  or as unary operands.  Limits: class by-value derived-to-base slicing,
  conversion-operator combinations and joint member/free overload ranking
  remain (member class-RHS and compound/postfix first-parameter derived-to-base
  references landed in later items).

- **Member binary operators with class RHS**
  (`tools/ncc_cpp_opmemberclass_gate.sh`): `try_overload_binop`'s member path
  accepts class-valued right operands in addition to one-word scalars and
  validates the selected parameter through `op_free_arg_conv`, allowing
  same-class value/reference parameters and derived-to-base reference
  parameters with inheritance/access checking.  Member call emission widens
  reference class operands to 2-word pointer pairs and applies the base
  subobject offset via `emit_pair_add_offset`, passes by-value class operands
  as one-word object addresses, casts scalar RHS operands via `px_cast_stack`
  and computes argument words from `mt_words`.  Works for
  `V::operator+(const V&)`, class comparisons, by-value class parameters and
  derived/multiple-inheritance RHS operands; private inheritance rejects
  `!C0058`.  Limits: by-value class operands are passed by object address
  without full copy-constructor slicing semantics; derived-to-base references
  in compound/postfix first parameters and member compound operators taking
  class RHS remain, along with class-conversion operands, conversion-operator
  combinations and joint member/free overload ranking.

- **Two-word scalar operator operands and deferred overload ties**
  (`tools/ncc_cpp_optwoword_gate.sh`): member and free binary operators accept
  arithmetic source operands on both sides, including two-word `double` and
  `long long` values (`kind_is_arith` gates the operand kinds and
  `op_scalar_conv_ok` accepts `double`/`long long` source kinds as well as
  one-word arithmetic sources).  `op_stash_value`/`op_reload_value` stash and
  reload one- or two-word operands in a frame temp pair while preserving the
  native eval-stack word order (`double` is hi-below-lo, `long long` is
  lo-below-hi) and use explicit `ADDI r3,r14,-N` frame addressing (direct
  negative LD/ST immediates are zero-extended by the NaN16 core).  Member
  operators reload two-word RHS values, cast them to the selected parameter
  through `px_cast_stack` and derive call words from `mt_words`; free
  operators rebuild both operands in parameter ABI form, mixing class
  by-value/reference parameters with two-word scalar parameters in either
  operand position, and support conversions among `int`, `float`, `double`
  and `long long` (including double->int/float/long long, long long->double/int
  and float->double).  Typed overload resolution now defers the `!C0061`
  ambiguity diagnostic: `lookup_tie_check` returns a signature-conflict flag
  and `sym_method_lookup_typed`, `sym_call_lookup_typed` and
  `sym_ctor_lookup_typed` clear that flag when a later candidate has a
  strictly higher score, so a later exact overload supersedes an earlier
  lower-scoring conversion tie while true ties (including a three-way
  conversion tie) still report `!C0061`.  `try_overload_binop` also preserves
  the original token line across synthetic operator-token synthesis for
  diagnostics.  Limits: postfix operators still use their fixed dummy/class
  forms and joint member/free overload ranking and conversion-operator operand
  combinations remain (two-word compound-assignment RHS operands landed in the
  next item).

- **Two-word scalar RHS operands in compound-assignment operators**
  (`tools/ncc_cpp_opcompwide_gate.sh`): class member and free compound
  assignments (`+= -= *= /= %= <<= >>= &= |= ^=`) accept one- or two-word
  arithmetic scalar RHS operands (`kind_is_arith`, including `double` and
  `long long`).  The RHS is stashed with `op_stash_value` while the widened
  hidden-`this` pair stays on the eval stack and reloaded with
  `op_reload_value` in source word order before casting through
  `px_cast_stack`; call argument words come from `mt_words`.  Member and free
  compound paths support two-word RHS parameters/sources and conversions
  among `int`, `float`, `double` and `long long` (double->int/long long,
  long long->double/int, int/float->double/long long), keep member/free
  reference-returning operator results as lvalues for member access, and use
  the deferred-tie typed free resolver so exact overloads win over lower
  conversion ties.  The synthetic compound token preserves the source line for
  diagnostics; class-valued compound RHS operands without a matching
  class-valued overload reject with `!C0045`.  Limits: class-conversion
  operands, conversion-operator combinations and joint member/free overload
  ranking remain (compound/postfix derived-to-base first-parameter references
  and class-valued compound RHS operands landed in later items).

- **Derived-to-base first-parameter references in compound/postfix operators**
  (`tools/ncc_cpp_opbasecp_gate.sh`): free compound-assignment operators
  `operator+=(Base&, scalar)` and free postfix `operator++(Base&, int)` /
  `operator--(Base&, int)` validate their first class reference parameter
  through `op_free_arg_conv`, accepting exact `Base&` and derived-to-base
  bindings (with `base_conv_check` rejecting private inheritance with
  `!C0058`).  Before the call the compiler computes the base subobject offset
  with `base_conv_offset` and adjusts the widened receiver pair low word via
  `emit_pair_add_offset`, handling non-zero multiple-inheritance base offsets,
  reference variables and far/global object pairs; exact-base uses offset 0
  and a derived-class LHS is left at offset 0 for exact derived references.
  Free postfix still validates its dummy `int` second argument through
  `op_free_arg_kind` and emits the 3-word (reference pair + dummy int) call;
  member compound/postfix operators on derived classes continue to adjust
  through typed method lookup.  Synthetic postfix operator tokens preserve
  source lines for diagnostics.  Limits: class-conversion operands,
  conversion-operator combinations and joint member/free overload ranking
  remain (class-valued compound RHS operands landed in the next item).

- **Class-valued RHS operands in compound-assignment operators**
  (`tools/ncc_cpp_opcompclass_gate.sh`): class member and free compound
  assignments accept class/struct RHS operands in addition to arithmetic
  scalars, stashing the one-word class object address/stack word order with
  `op_stash_value` while the widened hidden-`this`/LHS pair remains on the
  eval stack.  The member path validates the selected parameter through
  `op_free_arg_conv` (standard scalar conversions, by-value class one-word
  address, class reference widened to a 2-word pointer pair with
  `base_conv_offset` + `emit_pair_add_offset`, including derived-to-base and
  non-zero multiple-inheritance offsets); call words come from `mt_words` and
  reference-returning results remain lvalues for member access.  The free
  path records the selected second parameter kind/offset in
  `NCC_FOPARG[14]`/`[15]`, accepts scalar, by-value class and class-reference
  parameters, widens/adjusts reference class RHS operands in the call ABI,
  and preserves scalar conversion/casting behavior.  Private inheritance
  rejects with `!C0058` in both member and free paths, and class RHS with no
  matching overload still reports `!C0045`.  Limits: conversion-operator
  combinations in binary overload ranking and joint member/free overload
  ranking remain (conversion-operator compound RHS and class-to-class
  conversion operands landed in later items).

- **Conversion-operator RHS operands in compound-assignment operators**
  (`tools/ncc_cpp_opcvcomp_gate.sh`): `op_free_arg_conv`'s scalar branch now
  accepts a class operand with an implicit conversion operator to an
  arithmetic parameter target: it probes `ty_convop_score` (skipping explicit
  conversion operators) and saves/restores `W_MT_SYM`/`W_MT_SCAN`/
  `W_MT_LOOKUP`/`W_MT_RET` around the probe so the selected member/free
  compound operator remains intact.  Member compound validation now routes
  all parameters through `op_free_arg_conv`; member/free compound reload then
  casts via the new `op_cast_arg` helper, which marks a class source's
  one-word object address as an lvalue (`W_LTYPE`, `W_LVAL=1`, `W_LBIT=0`)
  before `px_cast_stack`/`try_user_conv_op` emits the conversion-operator call
  and preserves `W_MT_*` state across conversion lookup.  Supports exact
  conversion-operator results (`operator int()`, `operator double()`) and
  chained standard conversions to `int`/`long long`/`double` parameters,
  reference-returning results stay lvalues, and explicit-only conversion
  operators reject with `!C0045`.  Limits: binary overload ranking between
  class-valued and converted candidates, conversion-operator combinations and
  joint member/free overload ranking remain (class-to-class conversion operands
  landed in the next item).

- **Class-to-class conversion operands in overloaded operators**
  (`tools/ncc_cpp_opclscv_gate.sh`): `ty_match_score` reference-parameter
  matching now falls back to converted temporaries: a class argument probes
  `ty_convop_score` for a conversion operator returning the target class, and
  a non-class argument probes `ty_convctor_score` for an implicit conversion
  constructor to the target class (explicit conversions are skipped).
  `op_class_conv_to` validates conversion of an operand to a target class/union
  (conversion operator for class sources, conversion constructor for scalar
  sources) while saving/restoring `W_MT_*` lookup state.  `op_free_arg_conv`
  returns kind 3 for a by-value class argument requiring conversion and kind 4
  for a converted temporary bound to a class reference parameter, alongside
  existing kinds 1 (by-value) and 2 (direct class reference).  Member/free
  binary, unary, and compound-assignment emission handles kinds 3/4: kind 3
  converts through `op_cast_arg` to the target class value address (one word);
  kind 4 converts to the target base-class temporary then widens with a high
  zero word/adjusts direct reference offsets as appropriate; exact/by-value and
  direct derived-reference behavior is unchanged.  Supports conversion
  operators returning class types and implicit conversion constructors for
  member/free binary and compound-assignment operands, with explicit-only
  conversions rejecting with `!C0045`.  Limits: full ranking between built-in
  and class-valued/converted overload candidates, conversion-operator
  combinations and joint member/free overload ranking remain (deferred binary
  class-conversion operand handling landed in the next item).

- **Deferred class conversion operands in built-in binary operators**
  (`tools/ncc_cpp_opbincv_gate.sh`): parser binary levels (`p_mul`, `p_add`,
  `p_shift`, `p_rel`, `p_eq`, `p_band`, `p_bxor`, `p_bor`) no longer eagerly
  convert class operands before overload resolution; they preserve the left
  and right lvalue states (`W_PB_LLVAL`/`W_PB_RLVAL`) and pass the left state
  to `p_binop` in r4.  `p_binop` tries `try_overload_binop` with the original
  class operand types first, so class-valued member/free candidates win over
  conversion-operator fallbacks in both operand positions.  If no overload
  matches, the deferred fallback converts the right class operand, then the
  left class operand, through `px_op_convert_class`; when converting the left
  operand the right operand is stashed/reloaded with `op_stash_value`/
  `op_reload_value` to preserve one/two-word eval-stack order, and operand
  type slots are updated.  Class operands with no usable implicit conversion
  are rejected with `!C0045`.  Nested user-defined conversions are prevented:
  `W_CCQ_DEPTH` guards `tms_ref_conv`/`tms_try_user` and `ty_convop_score`
  refuses nested conversion-operator scoring, so chains such as
  `B::operator int()` plus `Q(int)` converting constructor cannot satisfy a
  single user conversion and hijack a free `operator&&(Q,Q)`.  Built-in
  preference for mixed user conversions is implemented with
  `ty_builtin_scalar_ok` (scalar kind or class with an implicit conversion to
  an arithmetic type) and `param_arg_class_anchor` (exact or derived class
  match for a parameter/by-value class or reference base): when a built-in
  binary operator is viable for both operands, `sym_call_lookup_typed` (while
  `try_overload_binop` sets `W_OVL_CTX`) rejects free candidates without a
  class anchor, and `op_free_exists2` uses the same check before the logical
  operator free-operator path.  `p_land`/`p_lor` now also trial-parse the RHS
  for class LHS (preserving built-in short-circuit evaluation when no ranked
  free operator applies) while member operators remain preferred.  Built-in
  scalar compound assignment sets `W_PB_NOOVL` so `p_binop` skips binary
  overload lookup and only performs the RHS conversion (e.g. `int += class`).
  Supports conversion operators producing `int`/`double`/`long long`, scalar
  compound RHS conversions, and class-valued overload precedence over built-in
  conversion.  Limits: full C++ conversion-sequence ranking between built-in
  and user-defined candidates (beyond the class-anchor preference),
  conversion-operator combinations and joint member/free overload ranking
  remain.

- **Joint member/free operator overload ranking**
  (`tools/ncc_cpp_opjoint_gate.sh`): ambiguous member/free operator lookup
  ties are deferred under `W_OVL_CTX` in `sym_method_lookup_typed` and
  `sym_call_lookup_typed`, and operator dispatch now records both candidates
  before emitting a call.  `try_overload_binop` captures the selected member
  operator (`W_OPJ_SYM`/`W_OPJ_RET`/`W_OPJ_MCLS`/`W_OPJ_MTIE`, with its
  parameter kind/offset and score in `W_OPJ_PTY`/`W_OPJ_PKIND`/`W_OPJ_POFF`/
  `W_OPJ_MSCORE`) before probing free operators, scores the member as the
  implicit object conversion (exact 100 or derived-to-base 50) plus the
  `ty_match_score` of the selected explicit parameter, compares that total
  with the free candidate's `W_FNC_BEST` score, reports `!C0061` on equal
  scores, and restores member lookup state (`W_MT_*`) plus `W_OP_*` metadata
  before emitting the winner.  `try_overload_unop` applies the same
  comparison using the implicit object score alone.  Class compound
  assignment (`p_assign`) and class postfix `++`/`--` (`pxf_go`) likewise
  capture a viable member candidate, probe free operators while preserving
  the widened receiver/RHS stack state, compare overload scores, defer lower
  tied member/free candidates so a strictly better opposing candidate wins
  without a spurious ambiguity, and restore the winning member/free state
  before emitting the call.  Covers exact member beats free family/base
  conversion, exact free derived/reference or scalar parameter beats
  inherited/weaker member conversion, conversion-operator operands, and
  member/free ties rejected with `!C0061` for binary, unary, compound and
  postfix forms.  Limits: candidate comparison uses the additive
  `ty_match_score` rank (100 exact, 50 same-ABI/derived, 40 scalar standard,
  30/20/10 conversion-operator, 20 conversion-constructor) rather than full
  C++ partial ordering; built-in-vs-overloaded conversion-sequence ranking,
  operator conversion-operator combinations, and ambiguity across multiple
  inherited base member operators remain.

- **Conversion-operator selection ambiguity diagnostics**
  (`tools/ncc_cpp_convambig_gate.sh`): `try_user_conv_op` tracks tie state
  (`W_CV_TIE`) across both the value-returning and reference-returning
  conversion-operator scans.  A strictly better `ty_match_score` clears the
  tie, exact `cv<target>` operators still resolve before scanning, explicit
  operators remain skipped in implicit contexts, and reference-returning
  candidates keep their -1 rank penalty so an equivalent value-returning
  operator does not tie.  Distinct conversion operators tied for the best
  requested target report `!C0061` for local copy-initialization,
  assignment, return conversions and explicit casts.  During direct
  free-function call argument parsing (`W_CALLFTYPE=0`, `W_CALL_DEPTH>0`),
  the diagnostic is deferred in per-depth `NCC_CVFLAGS` because the
  tentative overload may be replaced by overload resolution and its
  arguments reparsed; flags clear at each argument-parse attempt and
  `pp_args_no_resolve` reports `!C0061` if the selected call still depends
  on the ambiguous conversion, while exact overloads that avoid the
  conversion win cleanly.  Limits: ambiguous conversion-constructor
  sequences remain governed by prior ranking/ambiguity diagnostics;
  conversion-operator combinations across overloaded operator candidates
  and finer scalar promotion/narrowing sub-ranks remain.

- **Conversion-operator results chaining to base classes**
  (`tools/ncc_cpp_convbase_gate.sh`): `ty_match_score` now ranks derived
  class objects passed to base class value parameters (slicing score 50), so
  class-valued conversion-operator results can satisfy base parameters.
  `ty_convop_score` scans conversion operators over `NCC_CVRES`, the
  deduplicated table of declared conversion-operator result base types
  (`W_CVRES_N`, populated by `conv_res_add` from in-class and out-of-line
  declarations), including class and union result types while reference
  results are probed through `ty_ref`; exact target operators still take
  priority.  `try_user_conv_op` scans the same declared result list under a
  `W_CCQ_DEPTH` one-user-conversion guard and permits reference targets with
  class/union referents plus class/union targets to chain operators returning
  the target class, a derived class, or a derived class reference.  Emission
  validates base access
  (`base_conv_check`, rejecting private inheritance with `!C0058`), adjusts
  pointer/reference pairs with `base_conv_offset`/`emit_pair_add_offset`,
  registers derived value temporaries through `temp_register_runtime`,
  widens value-class results into pairs for reference targets and reduces
  pair results to one-word base addresses for class targets.
  `op_free_arg_conv` probes class operands against the reference parameter
  type so member/free/by-value operator arguments accept derived conversion
  results through both value- and reference-returning conversion operators;
  ties between multiple derived conversion operators report `!C0061`.
  Covers local/const reference binding and mutation, free/member/by-value
  operator arguments, and total/by-reference conversion results.  Limits:
  by-value conversion-operator results still pass base-subobject addresses
  without full copy-constructor slicing and nested class conversion chains
  remain (temporary lifetime extension for value conversion results bound to
  local references landed in the lifetime-extension slice below).

- **Recursive temporary-destructor guards**
  (`tools/ncc_cpp_temprec_gate.sh`): frame-scoped temporaries no longer
  share a single global guard word across recursive invocations.  Each
  function reserves 32 guard words at frame offsets 80..207 (locals and
  parameters, including the hidden `this` parameter, now start at offset
  208); the function entry prologue zeroes the guard area with `I_MEMSET`.
  `temp_register` allocates frame-relative guard slots through `W_TG_N` for
  mode-0 frame temporaries, and `temp_register_runtime` does the same for
  mode-2 frame pointer-slot temporaries while mode-1/3 global temporaries
  keep global guard words.  `NCC_TEMPS` entries carry a sixth guard-mode
  word so `temp_flush` loads, checks and clears either a frame-offset guard
  or a global guard word.  Recursive functions keep outer same-site
  temporaries alive across recursive calls and destroy each frame's
  temporaries independently in full-expression order.  Limits: at most 32
  distinct temporary sites per function use frame guards (pool exhaustion
  reports `!C0047`); the positive case also runs on native x86-64.

- **Scalar promotion and narrowing sub-ranks**
  (`tools/ncc_cpp_convpromo_gate.sh`): `ty_match_score` now distinguishes
  scalar promotions (45: `bool`/enum -> `int`, `float` -> `double`), scalar
  standard conversions (40), and narrowing conversions (35: floating ->
  integer, wider source to smaller target, and narrow integer targets in the
  one-word integer family while same-width family conversions remain 50).
  `tcqs_map` maps promotion conversion-operator results to 15 and narrowing
  results to 5 between the existing 30/20/10 user ranks.  Covers bool
  promotion over scalar conversions, `float` arguments selecting a `double`
  overload over `int`/`long long` (and narrowing `long long` -> `double`
  over `long long` -> `int`), conversion-operator `float` results preferring
  a `double` parameter over `long long`, and `double` -> `int`/`long long`
  narrowing ties reporting `!C0061`.  Limits: user-defined conversion
  combinations and built-in-vs-overloaded ranking remain; the existing
  ambiguous-operator gate uses a double -> int/long long narrowing tie.

- **Joint member/free partial-order ranking**
  (`tools/ncc_cpp_oppart_gate.sh`): `sym_call_lookup_typed` records the
  selected free candidate's per-argument component scores (`W_FNC_S0`/
  `W_FNC_S1`), and binary `try_overload_binop`, class compound assignment
  (`p_assign`) and class postfix `++`/`--` (`pxf_go`) record member
  components (`W_OPJ_M0`/`W_OPJ_M1`) plus saved free components.
  `op_partial_pick` replaces additive total-score comparison with
  per-argument dominance: member wins when its component is at least as good
  on every argument and strictly better on one, free wins symmetrically, and
  mixed trade-offs or component ties report `!C0061`.  Unary operators keep
  the single-argument score comparison.  Covers member-exact and free-exact
  dominance plus mixed inherited-base member vs derived-exact free binary
  and compound-assignment candidates rejected as ambiguous.  Limits:
  ambiguity between multiple inherited base member operators remains.

- **Inherited base member operator ranking**
  (`tools/ncc_cpp_opinh_gate.sh`): `op_lookup_method` now scans every direct
  base class when the derived class has no direct operator match, saving the
  first candidate's symbol/return/declaring-class/score/tie state in caller
  frame slots and continuing the base walk.  Higher-scoring candidates from
  another base replace lower-scoring ones (preserving base-subobject `this`
  adjustment for non-primary bases); equal scores from distinct base
  subobjects set `W_MLT_TIE` so joint member/free ranking reports `!C0061`
  when the member candidate is selected.  Covers two bases with int vs
  double member operators selecting the exact/conversion-ranked candidate
  and correcting `this` for the second base, plus equal-signature and
  equal-rank inherited candidates rejected as ambiguous.  Limits: ambiguous
  diamonds with shared base subobjects still report as equal-score ties
  without full virtual-base disambiguation.

- **Member subscript operator (`operator[]`)**
  (`tools/ncc_cpp_opsubscr_gate.sh`): `p_opname` recognizes `operator[]`
  by consuming the `[` `]` pair and synthesizing canonical operator id 34
  (`OP_SUBSCR`), supporting inline and out-of-line member definitions.
  In `p_postfix`, a class/struct subscript operand dispatches through
  `pxf_index_class`: it materializes the receiver, parses the index
  expression, looks up the typed one-argument member `operator[]`, validates
  and casts the index parameter through `op_free_arg_conv` (scalar standard
  conversions, class conversion operators, references and class values),
  stashes/reloads the index around hidden-`this` pair widening and receiver
  adjustment, emits the member call, and applies `p_set_call_result` so
  reference returns remain lvalues for assignment and nested subscripting.
  Missing operator rejects with `!C0045`.  Covers ref-return mutation,
  `long long` and class-conversion indexes, nested `x[x[1]-19]` indexing
  and out-of-line definitions.  Limits: virtual `operator[]` dispatch and
  explicit `.operator[](...)` syntax are covered by the following slices.

- **Member call operator (`operator()`)**
  (`tools/ncc_cpp_opcall_gate.sh`): `p_opname` recognizes `operator()` by
  consuming the `(` `)` pair and synthesizing canonical operator id 35
  (`OP_CALL`), supporting inline and out-of-line member definitions;
  `pss_method_try` excludes `operator()` from the named-method declaration
  path.  `pp_call_fp`/`pp_call_obj` dispatch calls on class variables and on
  references to class objects (unwrapping `TY_REF` by loading the pointee
  pair and exposing a far lvalue), and `p_postfix` dispatches any remaining
  class-typed receiver followed by `(` through `pxf_call_class`.  That helper
  preserves receiver value category, completes one-word receiver addresses
  to a low/high pair while skipping already-far pairs (such as `(*p)` or
  `(*this)`), synthesizes an `OP_CALL` method token with a `(` lookahead, and
  runs the ordinary typed member lookup/argument emission/overload machinery
  and `p_set_call_result`.  Missing `operator()` rejects with `!C0045` and a
  private operator rejects with `!C0058`.  Covers overloaded and inherited
  operators, global and reference receivers, temporaries, pointer
  dereference, functor chaining, conversion-constructor and conversion-
  operator arguments, reference returns/assignment, coexistence with
  `operator[]`, static local receivers and out-of-line definitions.  Limits:
  virtual `operator()` dispatch was already provided by `mt_args_emit`'s
  vtable path and is covered by the virtual operator dispatch slice below;
  explicit `.operator()(...)` member-name syntax is covered by the explicit
  member operator call slice below.

- **Virtual subscript dispatch and far-lvalue receivers**
  (`tools/ncc_cpp_opvirt_gate.sh`): `pxf_index_class` saves the receiver
  lvalue kind before parsing the index and skips hidden-`this` high-word
  widening when the receiver already left a far (low,high) address pair on
  the eval stack (reference variables, dereferenced pointers and `(*this)`),
  while local and temporary receivers still widen; this fixes `(*p)[i]`,
  `ref[i]` and `(*this)[i]` subscript calls.  After computing total call
  words, a virtual `operator[]` selection checks the selected method's
  virtual marker and the receiver static class's vclass entry, packs
  `(vptr_off << 16) | (argwords << 8) | slot` and emits `I_VCALL` (falling
  back to direct `I_CALL` for non-virtual, non-polymorphic or oversized
  calls), preserving `p_set_call_result` reference lvalues.  Covers
  non-virtual far receivers, temporaries and `(*this)`, virtual
  `operator[]` through base objects/pointers/references, multi-level
  overrides, out-of-line virtual base definitions, reference-returning
  virtual subscript assignment, and virtual `operator()` dispatch through
  `mt_args_emit`'s vtable path.  Missing operator rejects `!C0045` and a
  private virtual subscript rejects `!C0058`.  Limits: multiple polymorphic
  bases remain; explicit `.operator[](...)`/`.operator()(...)` member-name
  syntax is covered by the explicit member operator call slice below.

- **Explicit member operator call syntax**
  (`tools/ncc_cpp_opexp_gate.sh`): `pxf_dot` and `pxf_arrow` call
  `p_opname` on the token following `.`/`->` before `.*`/`->*` or method
  dispatch, so explicit operator-function-ids (`obj.operator()(args)`,
  `obj.operator[](i)`, `obj.operator+(x)`, unary and compound/postfix forms,
  `p->operator()(...)`, `this->operator()(...)`) are canonicalized to
  synthetic operator method tokens and dispatched through the normal typed
  member lookup/`mt_args_emit` path.  Overload selection, out-of-line
  definitions, reference-returning results, inheritance and virtual dispatch
  all apply, while `.*`/`->*` member-pointer syntax is unaffected because
  punctuator tokens return 0 from `p_opname`.  A free-only operator called
  with explicit member syntax rejects `!C0048` and a private explicit member
  operator rejects `!C0058`.  Covers overloaded `()`, mutable `[]` lvalues,
  binary/unary/compound/postfix operator names, normal member coexistence,
  reference/pointer/dereference/temporary receivers, out-of-line definitions,
  and virtual dispatch through base pointers/references.  Limits: conversion
  type spellings beyond what `p_typespec`/`p_ptr_suffix` parse and
  unqualified explicit operator calls outside member functions remain
  (explicit conversion-function calls and unqualified member operator calls
  landed in the next slice).

- **Local reference temporary lifetime extension**
  (`tools/ncc_cpp_tmplife_gate.sh`): `p_block` marks direct block statements
  (`W_STMT_DIRECT`) and `p_stmt` transfers the marker to `W_DECL_DIRECT`
  (cleared in `p_for` and `p_func`), so only auto locals declared directly in
  a compound block qualify.  `p_ref_init_value` saves `W_TMPN` before the
  initializer; after storing the referent, if the initializer registered a
  temporary and the declaration is an auto local direct-block reference, it
  pops the last pending `NCC_TEMPS` record, copies the 6-word record into
  `NCC_XTEMPS` (128-entry pool), and appends a count-0 sentinel cleanup entry
  `[xtemp index, 0, 0]` to `NCC_CLEAN`, preserving declaration order relative
  to local objects.  `emit_cleanups` recognizes count-0 sentinels, copies the
  referenced record into `NCC_TEMPS[0]`, sets `W_TMPN=1`, and calls
  `temp_flush`, reusing its guarded explicit/implicit destructor paths and
  pointer-slot modes at block exit and early return.  Covers functional-cast
  temporaries, class-returning call results, value conversion-operator class
  results, implicit member destructor traversal, rvalue-reference binding,
  ordering with local objects, nested blocks, loop iterations, early returns,
  lvalue references and non-extended full-expression argument temporaries;
  uninitialized references still reject `!C0057`.  Limits: static/file-scope
  reference extension and break/continue/goto or unbraced-scope exits
  (existing local-cleanup limitations) remain (conversion-constructor
  reference binding landed in a later slice).

- **Explicit conversion-function and unqualified operator calls**
  (`tools/ncc_cpp_convcall_gate.sh`): new `p_convop_name` recognizes a
  current `operator` token followed by a type token, consumes `operator`,
  parses the conversion type through `p_typespec`/`p_ptr_suffix` (supporting
  builtin, class, pointer and reference conversion results), copies the
  following `(` into the lookahead, and synthesizes the `cv<type>` method
  token with `W_HAVE=1`.  `pxf_dot`/`pxf_arrow` invoke it after `p_opname`,
  so `obj.operator T()`, `ptr->operator T()`, reference/temporary receivers
  and virtual, inherited or out-of-line conversion operators dispatch
  through typed member lookup/`mt_args_emit` (including reference-returning
  assignment and class/pointer results).  `pp_ident` also detects an
  unqualified explicit operator name in expression context, runs
  `p_opname`/`p_convop_name`, and dispatches the transformed name as a bare
  method call on `this` inside member functions (`operator()(args)`,
  `operator[](i)`, `operator+(x)`, ..., `operator T()`).  Missing
  conversion operators reject `!C0048` and private ones reject `!C0058`.
  Covers `.`/`->` explicit conversion calls on objects/references/pointers/
  temporaries, out-of-line definitions, virtual dispatch through base
  pointers/references, inherited conversion operators, value/pointer/class
  conversion results, reference-returning assignment and unqualified
  `()`/`[]`/binary/conversion calls inside members.  Limits: conversion
  type spellings beyond `p_typespec`/`p_ptr_suffix` and unqualified explicit
  operator calls outside member functions remain.

- **Built-in scalar conversion-operator selection and ambiguity**
  (`tools/ncc_cpp_opconvamb_gate.sh`): `px_op_convert_class` scans all
  implicit scalar conversion operators of a class operand (value
  `operator T` then reference `operator T&` for builtin scalar result types),
  skipping explicit conversion operators.  Exactly one implicit scalar
  conversion operator is emitted through `try_user_conv_op` and `p_emit_rv`;
  two or more distinct implicit scalar conversion operators are ambiguous for
  C++ built-in operators and report `!C0061` regardless of the other
  operand's type, matching C++ candidate ambiguity.  Covers single
  `int`/`double`/`long long`/reference conversion operators in mixed scalar
  binary and comparison expressions on either operand side, explicit+implicit
  fallback, pointer-conversion coexistence, and direct copy-initialization
  exact-target conversion remaining unaffected; negatives check two
  arithmetic conversion operators and value+reference operators of the same
  base type (`!C0061`).  The earlier `ncc_cpp_convctx_gate` positive was
  narrowed to single-operator cases with the same `!C0061`/`!C0045`
  negatives.  Limits: pointer conversion operators as candidates for
  built-in pointer operators and class/union conversion operator
  combinations remain (contextual boolean conversions landed in the next
  slice).

- **Contextual boolean conversion for class operands**
  (`tools/ncc_cpp_condbool_gate.sh`): new `px_conv_bool_class` scans
  declared conversion operators in `NCC_CVRES` (value and reference per base
  type), allows explicit `operator bool` (including bool-reference forms) in
  contextual-bool positions, classifies result types by category
  `bool > arithmetic > pointer`, selects the winning category and reports
  `!C0061` when multiple conversion operators tie in that category;
  non-class operands are left unchanged.  `px_cond_bool` invokes it so
  `if`/`while`/`for`/`do`/ternary conditions and built-in `&&`/`||` convert
  class objects instead of testing address truthiness, and `pu_lnot` uses it
  for `!`; `p_land`/`p_lor` builtin fallback now relies on `px_cond_bool`
  instead of the generic scalar conversion.  Covers `operator bool`/`int`/
  `double`/`long long`/pointer/`operator bool&`, explicit `operator bool`,
  bool-over-int preference, explicit bool with implicit int, rvalue
  temporaries and loops.  Negatives reject two arithmetic operators (`!C0061`),
  value+reference same-base operators (`!C0061`) and explicit `operator int`
  alone (`!C0045`).  Limits: class-typed conversion results requiring chained
  user conversions and other non-bool contextual conversions remain (switch
  integral conditions landed in a later slice).

- **Implicit conversion fallback past explicit operators**
  (`tools/ncc_cpp_expfb_gate.sh`): in an implicit context `try_user_conv_op`
  now records an exact explicit `cv<target>` conversion operator as a
  fallback (`W_CV_FB`/`FSYM`/`FSCAN`/`FOTY`) and continues scanning
  `NCC_CVRES` for implicit conversion operators, so an implicit operator
  needing a standard conversion (for example `operator double()` for an
  `int` target, `operator long long()` for `int`, or `operator int()` for a
  `bool` target) wins and is chained through `px_cast_stack`; explicit cast
  contexts still select the exact explicit operator immediately.  If no
  implicit candidate exists, the saved explicit candidate is restored before
  the existing `!C005D` implicit-use diagnostic.  Covers copy-initialization,
  assignment, function arguments, return conversions, explicit
  `operator bool` with implicit `operator int`, explicit `operator int&`
  with implicit `operator double`, and explicit casts still succeeding.
  Negatives check explicit-only `int` and `bool` copy-initialization
  (`!C005D`).  Limits: nested/multi-step user conversions and class-valued
  conversion chains remain.

- **Switch condition integral conversion for class operands**
  (`tools/ncc_cpp_switchcond_gate.sh`): `p_switch` calls new
  `px_switch_cond_class` after `p_expr`/`p_emit_rv` (before `temp_flush`) to
  convert class condition operands to an integral/enum scalar.  The helper
  scans declared conversion operators in `NCC_CVRES` (value and reference
  per base type), considers only non-explicit integral/enum result kinds
  (`TY_INT`, `TY_LL`, `TY_BOOL`, `TY_ENUM`), ignores floating/pointer/class
  conversion operators, requires exactly one such conversion operator
  (multiple report `!C0061`, none report `!C0045`), emits it through
  `try_user_conv_op` + `p_emit_rv`, and truncates two-word `long long` results
  to `int` via `px_cast_stack` for the 32-bit switch condition temporary.
  Covers `operator int`/`char`/`long long`/`bool`, `operator int&`,
  integral+double and integral+pointer coexistence, rvalue temporaries and
  default fallthrough.  Negatives cover multiple integral conversion
  operators (`!C0061`) and explicit-only/double-only (`!C0045`).  Limits:
  two-word switch values are truncated to the 32-bit switch temporary and
  enum conversion-operator declarations depend on existing enum type-name
  support.

- **Union member access and nested tag state preservation**
  (`tools/ncc_cpp_unionmem_gate.sh`): `member_search` now accepts `TY_UNION`
  in addition to `TY_STRUCT`, so union fields and array members resolve
  instead of reporting `!C0048`.  `p_struct_spec` saves the caller's
  `W_STRUCTID` at entry and restores it on return while still returning the
  resolved/defined type id in `r1`; this prevents a struct/union tag
  reference in a member declaration from clobbering the enclosing class's
  `W_STRUCTID` and corrupting the referenced type's size/member count through
  `pme_after`.  Covers struct members referencing tag types, union scalar and
  array members, union arrays, structs containing unions, nested composition
  and `sizeof` preservation; negatives check missing union/struct-union
  members reporting `!C0048`.  Restores the `ncc_iso_c17_gate` conformance
  checks.

- **Const-qualified member function parsing**
  (`tools/ncc_cpp_constfn_gate.sh`): `p_func`'s trailing-specifier loop now
  accepts the `const` keyword after the parameter list (alongside `&`/`&&`,
  `override`, `final` and pure-virtual `= 0`) and accepts the identifier
  token `noexcept` by spelling.  Inline and out-of-line const methods, const
  conversion operators, virtual const overrides and pure-virtual const
  declarations parse and dispatch normally through objects, const references
  and pointers.  Positive covers const getters/methods, `noexcept`, const
  conversion operators, out-of-line definitions, virtual const dispatch and
  pure-virtual const overrides; negatives reject private const members
  (`!C0058`) and missing const methods (`!C0048`).  Limits: pointer-to-const
  receiver tracking, member-access const enforcement and implicit operator
  receiver constness remain; const/non-const overload selection and virtual
  override const matching landed in the const-member overload slice below.

- **Reference binding to rvalue temporaries**
  (`tools/ncc_cpp_refrval_gate.sh`): `p_ref_init_value` detects a non-lvalue
  initializer (`W_LVAL==0`) after the class conversion-operator attempt and
  materializes a temporary before the existing reference-pointer store.
  Class target base types in local functions call `try_conv_ctor`, building a
  conversion-constructor temporary whose destructor cleanup is extended by
  the `NCC_XTEMPS` lifetime path.  Scalar/pointer/enum target base types
  allocate hidden frame storage (or global-arena storage for file-scope and
  static references), stash the source via `op_stash_value`, reload/cast it
  to the base type with `px_cast_stack`, store it into the temporary, and
  expose the temporary address as an lvalue for pointer-pair binding.  Covers
  const scalar/long long/bool/char/pointer references, arithmetic rvalues and
  cast-converted rvalues, lvalue references unchanged, local/global scalar
  refs, conversion-constructor class references with block/loop/functional-
  cast lifetime extension and rvalue references (`C&&`).  Negatives check a
  missing conversion constructor (`!C0054`) and private conversion
  constructor (`!C0058`).  Limits: conversion-constructor source standard
  conversions remain; global/static class-reference lifetime extension
  landed in the reference-lifetime slice below (function-reference-parameter
  binding landed in the next slice).

- **Reference-parameter rvalue temporaries in calls**
  (`tools/ncc_cpp_refarg_gate.sh`): new `ref_arg_materialize` materializes a
  non-lvalue source on the eval stack for a reference parameter: scalar/
  pointer/enum targets allocate hidden frame/global storage, stash/reload/
  cast/store the value and leave the temp address as an lvalue; class targets
  call `try_conv_ctor` for a conversion-constructor temporary registered for
  full-expression cleanup.  Free-call, constructor-reference and method-
  reparse reference argument paths invoke the helper before the `!C0055`
  lvalue error.  Free-call reference argument type recording now uses
  `W_ETYPE` instead of stale `W_LTYPE`, so exact overloads still beat
  conversion-constructor reference overloads after earlier calls; new
  persistent scratch fields were moved off the overlapping f64 runtime
  scratch area.  Covers free functions, methods, function pointers,
  constructor arguments, scalar reference parameters, mixed multi-argument
  calls, overload selection after method calls and destructor full-expression
  timing.  Negatives check missing/private conversion constructors
  (`!C0055`/`!C0058`).  Limits: class-valued conversion-constructor
  parameters and reference constructor parameters requiring source standard
  conversions remain (by-value scalar/pointer argument conversions landed in
  the next slice; reference constructor parameter conversions landed two
  slices later).

- **Scalar standard conversions for conversion-constructor arguments**
  (`tools/ncc_cpp_convstdarg_gate.sh`): `try_conv_ctor` records the selected
  constructor's first parameter type in `W_CC_PTY` and, for by-value scalar/
  pointer parameters whose type differs from the source, applies the required
  standard conversion with `px_cast_stack` before saving/reloading the source
  value for the constructor call; `W_CC_TGT` is preserved across the nested
  cast lookup so temporary destructor registration still sees the target
  class.  Covers `double` -> `int`/`long long`, `int` -> `long long`/`double`,
  `char` narrowing, pointer matching, overloaded conversion constructors
  selecting exact/standard-converted arguments, reference-local binding,
  const class-reference call argument temporaries and destructor timing.
  Negatives check incompatible source (`!C0054`) and explicit constructor
  copy-initialization (`!C005D`).  Limits: reference constructor parameter
  conversions landed in the next slice and class-valued constructor arguments
  landed two slices later.

- **Reference-constructor parameter standard conversions and lvalue reference
  argument temporaries** (`tools/ncc_cpp_refctorconv_gate.sh`):
  `ty_match_score` ranks scalar/pointer standard conversions against a
  reference parameter's base type using the same conversion ladder as
  by-value parameters (exact base matches still score 100; class-reference
  conversion-operator/constructor paths are unchanged).  `try_conv_ctor`
  normalizes a selected reference parameter to its referenced base type,
  applies `px_cast_stack` for differing arithmetic/pointer bases before saving
  argument words into the scratch area, and swaps a double source pair once so
  the scratch temporary is stored low-word-first for address binding while
  by-value argument reloading keeps eval-stack order.
  `try_conv_ctor_ref_lvalue` binds the original lvalue only when the
  referenced base matches the source type; converted bases fall through to
  value conversion and temporary binding.  New `ref_arg_lvalue_convert`
  (`W_RLV_TGT`) materializes converted temporaries for scalar/pointer lvalue
  arguments bound to mismatched reference parameters via `p_emit_rv` +
  `ref_arg_materialize` across free calls, constructor calls, method
  reparses, class assignment and reference initialization (including class
  reference temporaries from scalar lvalues with lifetime extension).  Covers
  `double` -> `const int&`, `int` -> `const double&`, `double` -> `const long
  long&`, `char` narrowing, direct constructor calls, lvalue/rvalue
  copy-initialization, reference-local binding/lifetime extension, call
  arguments, member initializers, non-const reference mutation, overload
  exact-vs-converted selection and destructor timing.  Negatives check
  missing conversion constructor (`!C0054`), explicit reference constructor
  (`!C005D`) and ambiguous reference constructors (`!C0061`).  Limits:
  rvalue-reference conversion-constructor parameters requiring conversions
  remain (class-valued conversion-constructor arguments and class-source
  conversion constructors landed in the next slice).

- **Class-valued conversion-constructor arguments**
  (`tools/ncc_cpp_convclsarg_gate.sh`): `try_conv_ctor` accepts `struct`/
  `union` class source expressions.  Constructor lookup runs under a
  conversion-depth guard (`W_CC_SDEP`) so conversion-constructor selection
  allows only one user-defined conversion; nested conversion-constructor or
  conversion-operator chains are rejected (`try_conv_ctor_ref_lvalue` uses
  the same guard).  For class sources `try_conv_ctor` normalizes the source
  object address to a pair, applies derived-to-base subobject adjustment
  (`base_conv_check`/`base_conv_offset`, `W_CC_CTGT`) when source and target
  class types differ, saves the address pair in the scratch area and reloads
  it as the constructor argument for both by-value and reference class
  parameters (the class-source path bypasses the scalar-reference
  scratch-address pass).  `ref_arg_lvalue_convert` also handles class sources
  to class reference targets: same/derived classes keep existing binding,
  unrelated classes materialize a conversion-constructor temporary via
  `try_conv_ctor` (after `try_user_conv_op` in call/reparse/reference-init
  paths); failed reference initialization reports `!C0054`.  Assignment
  conversion paths recompute the target copy size and preserve `W_TY_TMP`
  across `p_emit_rv`, preventing converted class-source assignments from
  corrupting neighboring locals.  New scratch fields
  `W_CC_CLASS/SDEP/CTGT` and `W_RLV_KBASE` use verified-free words
  `0xF0AB4-0xF0AB7`.  Covers `C(const A&)`, `C(A)`, derived `D` -> `B`
  parameter, lvalue/rvalue sources, copy/brace/direct initialization, arrays,
  return/global initialization, implicit and user `operator=`, free/method/
  by-value call arguments, reference lifetime extension and destructor
  timing.  Negatives check explicit (`!C005D`), private (`!C0058`), missing
  reference conversion constructor (`!C0054`) and a rejected two-user
  conversion chain (`!C0055`).  Limits: rvalue-reference conversion-
  constructor parameters require conversions (landed in the next slice) and
  conversion-operator/constructor ambiguity resolution remains.

- **Rvalue-reference conversion-constructor parameters**
  (`tools/ncc_cpp_rrefctor_gate.sh`): `p_assign` records the completed
  expression's value category in `W_ARG_RVAL` (rvalue for lvalue address
  pairs, class rvalues and rvalue references; lvalue for scalar loads and
  class lvalues).  `ty_match_score` accepts rvalue-reference parameters for
  rvalue operands, exact scalar/class base matches, derived conversions and
  scalar/pointer standard conversions from rvalues or differing-type lvalues
  (where the conversion yields a prvalue), rejects same-type lvalues and class
  lvalues, and adds a one-point rvalue-ref preference (`W_CTL_RBON`) over
  lvalue-reference bindings while preserving by-value/lvalue ambiguity
  behavior.  `try_conv_ctor` accepts rvalue-reference class sources (for
  example `std::move(a)` or `static_cast<A&&>(a)`), normalizing them to the
  referent class type for the class-source address-pair path; overloaded
  assignment results clear `W_RVAL` so nested assignment trials keep their
  lvalue category.  Scalar reference casts (`static_cast<int&&>(x)`, `(int&&)x`) retain the operand
  lvalue address instead of emitting a load as an rvalue.  Direct
  constructor-call argument handling resolves mixed reference-parameter
  overloads using the selected parameter type (`W_PCA_RTYP`) and materializes
  a temporary of the selected reference base; `p_decl_init` rejects a class
  target left with a scalar or unrelated class source after conversion
  (`!C0054`).  New scratch fields `W_ARG_RVAL`/`W_CTL_PRR`/`W_CTL_RBON`/
  `W_PCA_RTYP` use verified-free words `0xF0AB8-0xF0ABB`.  Covers scalar
  double/int/long long conversions to rvalue-ref constructors, direct and
  implicit mixed rvalue-vs-lvalue-ref overload selection, xvalue casts and
  `std::move`, class `A&&` from temporaries, `std::move` lvalues and derived
  sources, reference lifetime extension, call arguments and destructor
  timing.  Negatives check lvalue scalar and lvalue class rejection
  (`!C0054`), explicit rvalue-ref constructor (`!C005D`), ambiguous
  rvalue-ref constructors (`!C0061`) and private rvalue-ref constructor
  (`!C0058`).  Limits: further rvalue-reference function/method conversion
  subtleties and multi-argument mixed-reference conversion materialization
  remain.

- **Conversion-operator vs converting-constructor ambiguity**
  (`tools/ncc_cpp_convctorambig_gate.sh`): `conv_path_guard` probes both
  implicit conversion paths for a class source and a class (or
  reference-to-class) target.  `try_user_conv_op` probe mode (`W_CV_PROBE`)
  reports whether an implicit conversion operator is viable without emitting
  IR or the explicit-fallback diagnostic, skips explicit operators in
  implicit contexts, records viable explicit candidates in the existing
  `W_CV_FB` fallback fields (including scan/reference paths so both-explicit
  implicit uses report `!C005D`), ranks value-returning operator results as
  prvalues for rvalue-reference targets, and normalizes reference source
  types to their class.  `sym_ctor_lookup_typed` probe mode (`W_CTL_PROBE`,
  `W_CTOR_IMPLICIT=1`, conversion depth 1) reports whether an implicit
  converting constructor is viable while deferring tie/access diagnostics.
  Both implicit paths report `!C0061` before accessibility is checked, so
  private conversion operators/constructors still participate in ambiguity;
  explicit operator + implicit constructor selects the constructor, implicit
  operator + explicit constructor selects the operator, both explicit report
  `!C005D`, and identity/derived-to-base conversions bypass the guard so
  copy/move constructors and reference forwarding keep their existing path.
  Probes restore parser/method-lookup scratch (`W_MT_*`, `W_CONV_EXPLICIT`,
  `W_CCQ_DEPTH`, `W_CTOR_IMPLICIT`, `W_ARG_RVAL`) and temporarily suppress
  member/constructor access and lookup-ambiguity diagnostics.  The guard
  runs in `px_cast_stack`, call-argument reference conversion
  (`pp_call_args_parse`, method reparse `mcr_arg_ref`), reference
  initialization (`p_ref_init_value`), converting-constructor reference
  arguments (`p_ctor_args_emit`/`pca_ref_arg`, updating the recorded argument
  type after conversion) and reference returns (`p_return`).
  Direct-initialization casts to class type (`C`-style/`static_cast<C>`)
  prefer viable converting constructors, including explicit ones
  (`conv_ctor_lookup` honors `W_CONV_EXPLICIT`); copy-initialization/list
  contexts keep ambiguity.  Completing a forward-declared tag reuses its type
  id (`pss_reuse_type`) so declarations/references to the incomplete type
  keep the completed class, and out-of-line function/operator definitions
  inherit the prototype's explicit marker.  New scratch fields `W_CTL_PROBE`,
  `W_CV_PROBE`, `W_CVP_OP`, `W_CVP_CT`, `W_CVP_MTSP/MSCN/MLKP/MRET`,
  `W_CVP_IMP/DEP/TGT/SRC/BASE/EXP`, `W_TUC_RVAL/SCORE` use verified-free
  words `0xF0ABC-0xF0ACB`.  Positive coverage includes implicit operator +
  explicit constructor across copy/ref/rvalue-ref initialization,
  assignment, reference/by-value call arguments, constructor reference
  arguments, return conversion and direct/static casts; forward-declared
  target class and out-of-line explicit marker; scalar conversion-operator
  sanity; native x86-64.  Negatives check `!C0061` for both-implicit
  copy/ref/assignment/call/constructor-reference/rvalue-ref conversions and
  for private-operator/private-constructor ambiguity, `!C005D` for
  both-explicit copy/reference initialization, and `!C0058` for a lone
  private conversion operator.  Limits: mixed-reference overload resolution,
  non-const lvalue-reference temporary binding, further conversion-ranking
  and multi-argument constructor conversion edges remain.

- **Const-aware reference binding and temporary restrictions**
  (`tools/ncc_cpp_refbind_gate.sh`): `TY_REF` sign flags now encode rvalue
  reference (bit 0) and const referent (bit 1).  `ty_ref`/`ty_rref`/
  `ty_cref`/`ty_crref` share a cached maker (`W_REF_SIGN`), `ty_is_rref`
  tests bit 0, and new helpers `ty_is_cref`, `ty_is_nonconst_lref`,
  `ty_ref_temp_ok` and `ref_lvalue_bind_ok` enforce binding rules:
  `p_ptr_suffix` propagates top-level `const` through `&`/`&&`, clears base
  const at pointer declarators and tracks post-star `const` for
  `T* const&`; `pp_var_ok` clears stale `W_RVAL` on variable loads and
  `p_set_call_result` propagates constness from const reference return
  types.  Non-const `T&` rejects rvalue temporaries, converted temporaries,
  const lvalues and xvalues; `const T&` accepts lvalues/rvalues/converted
  temporaries; `T&&`/`const T&&` accept rvalues/xvalues and converted lvalue
  temporaries but reject same-type lvalues; derived-to-base lvalues bind
  directly.  `expr_update_argcat` refreshes `W_ARG_RVAL` at expression ends
  using bit-tested rref types.  Recorded argument arrays encode bit 30
  (present), bit 31 (rvalue) and bit 29 (const lvalue) through
  `ty_arg_encode`; `ty_match_score` decodes them, rejects non-const
  lvalue-ref parameters for rvalue/converted/const-lvalue arguments, rejects
  conversion temporaries for non-const lrefs, and computes secondary
  `W_TMS_REFQ` cv-reference preference accumulated by free-function, method
  and constructor typed lookups so non-const `T&` wins lvalue overload ties
  over `const T&` without changing primary scores or operator partial-order
  ranking.  `try_user_conv_op` skips value-returning conversion operators
  for non-const `T&` targets, `conv_path_guard` excludes converting
  constructors there, `conv_ctor_lookup` encodes source arguments, and
  `ref_arg_materialize`/`ref_arg_lvalue_convert` reject non-const `T&`
  temporaries.  Free-call tentative overload ref-binding failures defer via
  per-depth `NCC_REFERR`, allow const/non-const/rref overload selection and
  reparse, and report `!C0055` if the selected overload still fails;
  `ctor_arg_uniform_ref` keeps `W_CTA_DIFF` sticky after the first mismatch
  so a third mixed-reference constructor cannot re-establish a spurious
  uniform parameter type.  Operator overload probes save/restore
  `W_ARG_RVAL` around selection.  New scratch fields `W_REF_SIGN`,
  `W_REF_TMP`, `W_RAM_TGT`, `W_CTL_ARGCAT`, `W_CTA_DIFF`, `W_OP_OLDRV`,
  `W_TMS_REFQ`, `W_FNC_CREFQ/BREFQ`, `W_MLT_CREFQ/BREFQ`,
  `W_CTL_CREFQ/BREFQ` and `W_TMS_CONST` use verified-free words
  `0xF0ACC-0xF0ADA`; `NCC_REFERR` occupies 16 words at 2083740.  Positive
  coverage includes const refs to rvalues/conversions, lvalue mutation via
  non-const refs, rvalue and const-rvalue refs, converted lvalue to rvalue
  ref, free/method/constructor overload selection across `T&`/`const T&`/
  `T&&`, const lvalue arguments, class reference overloads, constructor
  reference arguments and native x86-64.  Negatives check `!C0055` for
  free/method/constructor reference parameters receiving rvalues, converted
  lvalues, class temporaries, conversion-operator temporaries, const
  parameters or lvalues bound to `T&&`, plus `!C0054` for non-const
  reference local initialization from rvalues, temporaries, const variables
  and const-rvalue-reference lvalue binding.  Limits: const provenance is
  tracked for variables, const reference parameters and const reference
  return types, while general const object/member/pointer-derived
  const-correctness propagation and exact standard diagnostic wording remain;
  operator-overload explicit operand probes still rank operands as lvalues
  for legacy partial-order compatibility; multi-argument constructor
  by-value conversions remain.

- **Direct constructor argument conversions**
  (`tools/ncc_cpp_ctorargs_gate.sh`): `p_ctor_args_emit` snapshots parser,
  IR, frame-allocation and temporary-cleanup state per nesting depth in
  `NCC_CTORSNAP` (16 x 160 words, saving `W_IRPC`, `W_LOCALB`, `W_GLOBP`,
  `W_TMPN`, `W_XT_N`, `W_TG_N`, `W_GUARD_N`, `W_CLEAN_N` and `W_STRP` at
  slots 149-157), with per-depth `NCC_CTA_FLAGS` (bit 0 reparse, bit 1 brace
  delimiter) and `NCC_CTA_SYM` selected-symbol storage.  After the first
  pass parses arguments, resolves overloads and checks explicit/list-init
  access, the selected constructor's parameters are scanned: `TY_REF`
  parameters are skipped (reference binding is already handled), while
  by-value parameters are compared against the masked recorded argument types
  (`0x1FFFFFFF`).  On a mismatch the snapshot and frame/IR/temp counters are
  restored, per-depth argument state and the call word count are reset, the
  brace/paren delimiter is reopened, and `pcr_l` reparses each argument with
  the selected parameter type: reference parameters enter the existing
  reference pipeline (`pca_ref_have_ty`), while by-value arguments run
  `try_refconv_lvalue_cast` or `p_emit_rv`, derived-to-base class slicing via
  `ctor_arg_class_slice` (pointer-type accessibility check plus base-offset
  adjustment for one-word or far-pair object addresses), and
  `px_cast_stack`; class-involved conversions must actually produce the
  target type, otherwise `!C0029` is reported.  Nested constructor calls
  restore the enclosing brace flag and saved selected symbol, so brace calls,
  nested reparses and side-effecting arguments evaluate once.  Class by-value
  constructor arguments use a one-word object address (far lvalue pairs drop
  their high word), fixing mixed scalar/class parameter word counts and callee
  copy strides, while reference arguments remain two-word pointer pairs.
  New scratch words `W_CR_NEED`, `W_CR_I`, `W_CR_PTY` and `W_CR_PARS` use
  `0xF0ADB-0xF0ADE`; `NCC_CTORSNAP` is at 2150000, `NCC_CTA_FLAGS` at
  2083792 (moved off the free-call `NCC_PTRERR` array at 2083760, which had
  interpreted the bit-1 brace flag as deferred error code 2 when a brace
  constructor call appeared inside a free-call argument) and `NCC_CTA_SYM`
  at 2083776.  Positive coverage includes
  scalar/double/long long/float conversions, multi-argument and two-word
  parameters, brace and functional calls, class-valued converting
  constructors and conversion operators, multiple-inheritance derived-to-base
  slicing, reference/conversion mixes, nested side effects,
  global/member/base initializers and `new`, plus native x86-64.  Negatives
  check `!C0029` for missing conversions, explicit-only converting
  constructors/operators and two-user conversion chains, and `!C0058` for
  private converting constructors/operators and private base slicing.
  Limits: overload selection still uses first-pass argument types, braced
  initialization does not yet diagnose C++ narrowing, direct function-style
  brace casts (`T{...}` functional casts) remain unsupported, by-value class
  slicing copies the base subobject bitwise rather than invoking a copy
  constructor, and conversion-sequence ranking beyond the selected-parameter
  cast remains.

- **Pointer conversion operators in built-in operators**
  (`tools/ncc_cpp_ptrconv_gate.sh`): `px_op_convert_class` now scans declared
  conversion-operator result types in `NCC_CVRES` after the built-in scalar
  operator probe, accepting pointer results (value `operator T*()` and
  reference `operator T*&()`).  Scalar conversion results keep precedence
  when both categories are declared (so existing scalar operator behavior
  such as `p + 1` remains), explicit operators are skipped in implicit
  contexts, and distinct implicit pointer results report `!C0061`.
  `px_op_convert_class_ptr` provides a pointer-only probe for contexts that
  require a built-in pointer operand: unary `*` falls back from member
  `operator*()` to pointer conversion; class subscripting with no viable
  member `operator[]` restores the token, saves the index category and
  stashes the index, converts the receiver to a pointer, reloads the index
  preserving its category, and reuses the pair-aware `BIN_ADD` binary path to
  produce a far lvalue of the pointee type.  `p_binop` requests the
  pointer-only conversion when the other operand is already a pointer and
  falls back to generic conversion when no pointer operator applies,
  preserving scalar index conversions and supporting pointer arithmetic on
  either side, difference, comparisons, dereference and subscript read/write.
  Covers reference-returning pointer conversions, inherited and
  multiple-inheritance conversion operators, temporaries, globals, class
  index conversion and double/void/base pointers; native x86-64 too.  No new
  scratch fields are added (existing `W_OP_*`, `W_IDXPTR`/`W_IDXTYPE` and
  frame slots are reused).  Negatives check `!C0045` for explicit-only,
  missing or scalar-only pointer operands, `!C0058` for private pointer
  operators, `!C0061` for ambiguous pointer result operators and `!C0044` for
  explicit-only dereference.  Limits: pointer conversion operators do not
  enable `->` member access (C++ requires a member `operator->`); built-in
  compound pointer assignment/`++`/`--` on converted prvalue pointers are not
  provided; and `nullptr_t` remains an integer-like enum constant, so a class
  declaring both scalar and pointer conversion operators keeps the existing
  scalar-conversion preference in integer/null comparisons unless the other
  operand is a pointer.

- **Function-style brace casts**
  (`tools/ncc_cpp_bracecast_gate.sh`): `pp_ident` recognizes a type name
  followed by `{` and sets `W_FCT_BRACE` (`0xF0ADF`) before `pp_call`;
  `p_unary` sets the same flag for keyword scalar types after `p_typespec`.
  `pp_fcast` consumes the type name, then uses direct-list constructor
  arguments with `W_CTOR_BRACE=1`/`W_CTOR_NOEXP=0` for classes with
  constructors (allowing explicit constructors and reusing constructor
  argument conversion reparse), or `p_init_braced` for constructor-less
  aggregates; aggregate initialization saves/restores temporary bookkeeping,
  eval stack pointer and parser type scratch (`W_TY_ID`, `W_TY_TMP`,
  `W_ITYPE`) so nested brace casts do not corrupt enclosing assignments or
  initializers.  `p_scalar_fcast_body` accepts a brace operand (single
  expression cast or empty-brace value initialization to zero words), and
  `p_tok_agg_match` recognizes a matching `T{...}` expression as a
  whole-object aggregate initializer so nested `T{S{...}, x}` expressions
  and member assignments copy with the correct size/state.  Covers
  class/scalar/aggregate brace casts, multi-argument non-narrowing
  conversions, explicit/default constructors, empty braces, nested
  casts/braces, member assignment, global initializers, temporary destructor
  timing, typedef scalar targets, calls and member access; host semantics
  match clang++ and native x86-64.  Negatives check `!C0023` for missing
  closing braces/extra scalar elements, `!C0029` for bad constructor arity,
  `!C0058` for private constructors, `!C0009` for a non-type identifier
  followed by `{`, and `!C005A` for abstract class construction.  Limits:
  braced casts do not diagnose C++ narrowing (same as existing direct-list
  declarations), standalone type-brace expression statements at statement
  start (`I{7};`) still parse as ambiguous declarations, class-valued
  aggregate members initialized directly from class rvalues/parameters
  follow existing `p_init_value` limitations, and aggregate-array brace
  initializers containing functional-cast elements remain limited to
  nested-brace form.

- **Derived-to-base by-value class slicing**
  (`tools/ncc_cpp_valslice_gate.sh`): the class subobject slicing helper is
  generalized as `class_value_slice` (also used by constructor-argument
  emission): for a source class deriving from the target class it verifies
  the conversion with pointer-type `base_conv_check`, computes the base
  subobject offset via `base_conv_offset`, adjusts one-word class object
  addresses with `I_PUSH`/`I_ADD` and far lvalue pairs with
  `emit_pair_add_offset` followed by dropping the high word, normalizes
  `W_LVAL=1` and records the target type in `W_ETYPE`/`W_LTYPE`.
  `px_cast_stack` invokes this after conversion operators/constructors fail,
  so ordinary free/funcptr/method calls, method argument reparse, class
  assignment, return conversions and subscript index parameters all slice
  by-value derived arguments to the correct base subobject (including
  non-zero multiple-inheritance offsets).  `op_class_conv_to` accepts
  derived-to-base class operand/target pairs for by-value operator
  parameters and returns kind 3 so existing operator emission passes them
  through `op_cast_arg`/`px_cast_stack`; free/member binary and unary
  operators, compound assignment and subscript indices accept derived
  arguments and enforce base accessibility.  Positive covers multiple-base
  offsets, multi-field base copies, declaration/assignment/return/mixed
  arguments, function-pointer/far-lvalue/reference/rvalue/global calls,
  free/member/unary/compound operators, subscript indices, protected base
  conversion inside a derived method, host clang++ parity and native x86-64.
  Negatives check `!C0058` for private/protected base slicing in
  free/method/operator/assignment/return contexts.  Limits: slicing copies
  the base subobject bitwise without running copy/move constructors and no
  virtual/base-offset chaining beyond `base_conv_offset`.

- **Typed lookup scratch preservation across conversion-operator scoring**
  (`tools/ncc_cpp_lookstate_gate.sh`): `ty_convop_score` already saved and
  restored the current parser token (`W_TKA`) around its synthesized
  `cv<type>` conversion-operator probes, but those probes use `mt_lookup`/
  `mangle_to_buf`, which also rewrite the shared token scratch `NCC_TSAVE`
  and the current token hash `L_HASH`.  Typed method lookup invoked from
  operator dispatch (`op_lookup_method`) stores its mangled lookup token in
  `NCC_TSAVE`, and typed constructor lookup (`sym_ctor_lookup_typed`) scans
  candidates against `NCC_TSAVE` and `L_HASH`, so scoring a class-valued
  argument against a non-matching class/scalar candidate (via `ty_match_score`
  -> `ty_convop_score`) corrupted the token/hash state and caused subsequent
  exact overload candidates to be skipped.  `ty_convop_score` now copies
  `NCC_TSAVE` to `NCC_CVQTSAVE` (2099900, 72 words) and `L_HASH` to
  `W_CVQ_HASH` (`0xF0AE0`) before probing, restoring both alongside `W_TKA`
  at `tcqs_restore` (mirroring the existing `ty_convctor_score` guards).
  Positive coverage includes class-valued member operator overload sets
  with scalar/other-class/ref overloads declared after the selected overload
  (both declaration orders), derived-to-base and conversion-operator
  arguments, scalar RHS ranking, and constructor overload sets mixing class,
  scalar and other-class parameters with exact, derived and converted
  arguments, matching clang++ and native x86-64.  Negatives cover unmatched
  member operators (`!C0045`) and constructors (`!C0029`), ambiguous
  multiple-base class-argument candidates for operators and constructors
  (`!C0061`), explicit-only copy-initialization (`!C005D`), private base
  slicing in operator/constructor calls (`!C0058`), and ambiguous
  conversion-operator candidates (`!C0061`).  Limits: ranking still uses the
  existing additive `ty_match_score` ranks (full conversion-sequence partial
  ordering and built-in-vs-overloaded candidate ranking remain), and no
  broader token-arena refactor was attempted beyond preserving `NCC_TSAVE`/
  `L_HASH` across conversion-operator scoring.

- **Global/static reference temporary lifetime extension**
  (`tools/ncc_cpp_reflife_gate.sh`): `p_ref_init_value` now detects
  file-scope references (`W_FUNCSYM==0`) and static-local references
  (`W_FUNCSYM!=0 && W_SCLASS==1`).  For class temporaries allocated in
  global storage (mode-1 `NCC_TEMPS` entries from functional/brace casts and
  `try_conv_ctor`), the newest pending temporary is removed from the
  statement cleanup list and registered in the global teardown list through
  `gobj_reg_for_type` (new helper `ref_ext_global_temp`): file-scope
  temporaries register with guard 0 and run at program exit in reverse
  declaration order, while static-local temporaries register with the
  static guard so destructors run only if initialization occurred.
  Static-local reference initializers are wrapped in a `guard_alloc` check:
  the first call initializes, stores the referent pointer, sets the guard
  and jumps over a slot-address `POP`; later calls skip the initializer and
  pop the already-pushed slot address, giving once-only initialization for
  scalar, class, existing-lvalue and conversion-constructor references.
  During a static-local reference initializer `W_REF_STATIC` forces
  `pp_fcast`, `try_conv_ctor` and `try_conv_ctor_ref_lvalue` to allocate
  temporary objects in global storage; `p_ref_init_value`'s scalar
  conversion-constructor path no longer skips global/static targets, so
  `const C& r = 5;` works at file scope and as a static local.  New scratch
  words `W_REF_STATIC`/`W_REF_GUARD`/`W_REF_L1`/`W_REF_L2`/`W_REF_SKIP`/
  `W_REF_DONE` use `0xF0AE1-0xF0AE6`.  Positive coverage includes global
  functional/brace/conversion-constructor/existing-object references,
  destructor ordering with global objects, static-local functional/brace/
  conversion-constructor references, once-only side effects, scalar static
  lvalue references, implicit member destructors and conditionally skipped
  static initialization, matching clang++ and native x86-64.  Negatives
  check `!C0054` for non-const temporary binding and unrelated class
  sources, `!C0057` for uninitialized static references, `!C005D` for
  explicit conversion constructors, and `!C0058` for private conversion
  constructors in global/static contexts.  Limits: runtime pointer-slot
  temporaries (struct-returning calls and class-valued conversion operators,
  modes 2/3) landed in the runtime pointer-slot lifetime slice below; local
  block-reference lifetime extension remains unchanged.

- **Runtime pointer-slot temporary lifetime extension**
  (`tools/ncc_cpp_refslot_gate.sh`): `temp_register_runtime` now selects the
  global pointer-slot path (mode 3) during static-local reference
  initialization (`W_REF_STATIC`) as well as for file-scope references, so
  struct-returning call results and class-valued conversion-operator results
  survive function return.  `ref_ext_global_temp` handles both mode-1 global
  object records and mode-3 pointer-slot records: it pops the pending temp
  and registers a global teardown entry via `gdst_register`, using mode 1
  for explicit destructors (global slot address + dtor symbol) or mode 2 for
  implicit member/base destruction (slot + class type), with guard 0 for
  file-scope references and the static guard for static-local references.
  `NCC_GDST` entries grow from 5 to 7 words (mode and class type appended)
  and `gdst_register` accepts `r6=mode`/`r7=type`; `gdst_emit_teardown`
  dispatches mode 0 fixed-base arrays as before, mode 1 by loading the
  object pointer from the global slot before calling the explicit
  destructor, and mode 2 by setting DI mode 5 and calling
  `emit_dtors_at_this` so member/base destructors load the pointer from the
  slot.  New scratch words `W_GDST_MODE`/`TYPE`/`R6`/`R7`/`DIA`/`DIM`/`DID`
  use `0xF0AE7-0xF0AED`.  Positive coverage includes global/static
  references to struct-returning calls and conversion-operator class results
  (explicit and implicit destructors, lvalue and rvalue references), mixed
  direct and pointer-slot destructor ordering, multiple pointer-slot
  references, conditional static initialization, clang++ parity and native
  x86-64.  Negatives cover `!C0054` non-const lvalue references to
  returned/converted temporaries, `!C005D` explicit conversion operators,
  and `!C0058` private conversion operators in global/static contexts.
  Limits: heap-backed `I_RETSTRUCT` objects are still not freed after
  destruction (matching existing temporary-cleanup behavior), and local
  block-reference lifetime extension remains unchanged.

- **Const-qualified member overload selection and virtual matching**
  (`tools/ncc_cpp_constsel_gate.sh`): `p_func` records trailing `const` in
  `W_M_CONST` and stamps `SY_USED` bit `0x01000000` on the method symbol;
  deferred replay preserves its Phase-1 symbol and virtual slot
  (`W_PF_PRESET` skips prototype-copy blocks), and out-of-line virtual
  definitions inherit virtual markers/slots in `link_proto_entry` after
  matching the full signature including const.  `sym_method_lookup_typed`
  filters non-const candidates on const receivers (`W_MT_RCCONST`,
  `W_MLT_CONSTMIS`) and prefers non-const overloads for non-const receivers
  on score ties (`W_MLT_CVQ`/`W_MLT_BCVQ`); `mt_args_emit` saves and
  restores receiver constness per nesting depth (`NCC_METHRC`) and reports
  `!C0048` when only non-const overloads exist for a const receiver.  Named
  method calls capture receiver constness from `W_LCONST`, functor calls
  preserve the object/reference symbol const bit (`pp_call_obj`), bare calls
  inside methods use the current method's `W_M_CONST`, and static methods
  bypass receiver const filtering.  `sym_same_sig`
  and `method_sig_match_sym` include const qualification so overloads remain
  distinct and virtual overrides require matching constness.  New scratch
  words `W_M_CONST`/`W_MT_RCCONST`/`W_MLT_CVQ`/`W_MLT_BCVQ`/
  `W_MLT_CONSTMIS`/`W_PF_PRESET` use `0xF0AEE-0xF0AF3`, and `NCC_METHRC`
  occupies 16 words at 2073720.  Positive coverage includes const/non-const
  overloads with and without arguments, const references, direct const
  objects and non-const references, bare calls inside const/non-const
  methods, explicit member `operator+` and call-operator overloads,
  out-of-line methods, virtual const/non-const overloads and overrides,
  out-of-line virtual overloads, and static methods called through const
  objects/references, matching clang++ and native x86-64.
  Negatives cover `!C0048` for non-const methods on const receivers
  (named/bare/functor) and missing methods, `!C0059` for const-mismatched
  virtual overrides in both directions, and `!C0058` for private const
  methods.  Limits: member access/mutation const enforcement, implicit
  operator-expression receiver constness, pointer-conversion const
  enforcement and member-function-pointer const qualification remain;
  pointer-to-const receiver tracking landed in the next slice.

- **Pointer-to-const receiver tracking**
  (`tools/ncc_cpp_ptrconst_gate.sh`): `ty_ptr` is refactored through
  `ty_ptr_q` with a cached sign bit (2 marks a pointer whose pointed-to type
  is const); `ty_ptr_const` creates/caches pointer-to-const types and
  `ty_ptr_is_const` tests the sign bit.  `p_ptr_suffix` captures `W_TCONST`
  before consuming each `*` into `W_PTR_CONST` and wraps the current base
  type with `ty_ptr_const`, preserving const across multiple pointer layers
  (`const A**`, `const A* const*`, ...).  Address-of wraps const lvalues as
  pointer-to-const, unary dereference propagates pointer pointee constness
  into `W_LCONST`, and arrow dispatch sets `W_MT_RCCONST` from the pointer
  type so `pxf_meth_ptr`/typed method lookup select const overloads and
  reject non-const methods through `const T*`.  New scratch words
  `W_PTR_CONST`/`W_PTR_SIGN` use `0xF0AF4-0xF0AF5`.  Positive coverage
  includes const-pointer arrow and dereference calls, const/non-const
  pointer variables, `A* const`, const pointer-to-pointer, const objects,
  pointer arrays, function parameters, overloaded pointer functions, casts,
  pointer-returning functions and virtual const/non-const overloads through
  `const B*`, matching clang++ and native x86-64.  Negatives cover `!C0048`
  non-const methods reached through const pointer arrow/dereference/
  parameter/pointer-to-pointer/explicit member operator calls, and `!C0058`
  private const methods through a const pointer.  Limits: pointer conversion
  and member mutation const enforcement landed in the next slice,
  member-function-pointer const qualification followed, and implicit
  operator-expression receiver constness followed after that.

- **Const pointer conversions and member mutation enforcement**
  (`tools/ncc_cpp_constenforce_gate.sh`): `ptr_const_check` walks target/
  source pointer layers and rejects dropping const at any layer; adding const
  is allowed at the outermost pointer layer and at deeper layers only when
  every outer target pointer layer is itself const (`A**` to `const A**` and
  `const A**` to `A**` are rejected, while `A*` to `const A*`, `A**` to
  `const A* const*` and `A**` to `A* const*` work).  `px_cast_stack` runs
  this check for implicit conversions (`W_CONV_EXPLICIT==0`) and reports
  `!C000B` on a const-dropping conversion; explicit casts
  (C-style/`static_cast`/`reinterpret_cast`/`const_cast`) set
  `W_CONV_EXPLICIT=1` and remain allowed.  A const-drop seen during a
  tentative free-call argument parse is recorded per call depth in
  `NCC_PTRERR` and deferred so overload resolution can reparse with a
  const-qualified overload; `pp_args_no_resolve` reports `!C000B` if no
  overload switch resolves it.  Arrow data-member access propagates
  `W_MT_RCCONST` into `W_LCONST` (static members clear it), dot access keeps
  receiver constness, and scalar prefix/postfix `++`/`--` reject `W_LCONST`
  lvalues; assignment and compound assignment already enforce `W_LCONST` via
  `!C000B`.  Positive coverage includes const-pointer arrow/deref/nested
  member reads, non-const pointer writes, implicit adding of const (`A*` to
  `const A*`, `A**` to `const A* const*`/`A* const*`), const pointer-to-pointer
  reads, static member writes through a const pointer, C-style/`const_cast`
  const-removal writes, clang++ parity and native x86-64.  Negatives cover
  `!C000B` const field mutation via arrow/deref/nested/postfix increment,
  const-dropping pointer initialization/assignment/argument/return/
  pointer-to-pointer, illegal deeper const addition on pointer-to-pointer,
  and method/constructor argument const drops.  Limits: explicit cast const
  enforcement and member-function-pointer const qualification followed, and
  implicit operator-expression receiver constness followed after that.

- **Member-function-pointer const qualification**
  (`tools/ncc_cpp_mfpconst_gate.sh`): trailing `const` on
  member-function-pointer declarators and abstract type-ids
  (`int (C::*p)() const`, `static_cast<int (C::*)() const>(...)`, C-style
  casts and typedefs) is parsed by `p_funcptr_decl`/`p_cast_type` and
  recorded as TY_FUNC TY_SIGN bit 1 (`ty_func_is_const`/
  `ty_func_set_const`).  `ty_func_from_method` preserves a method's
  `SY_USED` const bit on its function type, `method_sig_match` requires the
  expected function type's constness to match the candidate method, and
  `ty_func_same`/`ty_mfunc_same` provide structural exact matching for
  member-function-pointer arguments in `ty_match_score`, so overloaded
  methods and mfp parameters select the matching const overload.  Implicit
  mfp conversions require matching constness in either direction (`!C000B`),
  with tentative free-call deferral via `NCC_PTRERR`; `mfunc_receiver_check`
  rejects binding a non-const mfp to a const receiver through `.*`/`->*`
  with `!C0048` while const mfps bind to const and non-const receivers.
  Positive coverage includes const/nonconst overload selection,
  local/global/typedef/parameter/return declarations, `static_cast` and
  C-style type-ids, const receivers via object/reference/pointer/dereference,
  overloaded mfp parameter selection, virtual const/nonconst mfp dispatch,
  clang++ parity and native x86-64.  Negatives cover `!C0048` non-const mfp
  on const receivers and mismatched const overload addresses, plus `!C000B`
  implicit mfp const mismatches (drop/add const in init/assignment/argument/
  return and const target from a non-const cast result).  Limits: `const_cast`
  target/source validation landed in a later slice;
  implicit operator-expression receiver constness landed in the next slice.

- **Explicit cast const-qualification enforcement**
  (`tools/ncc_cpp_castconst_gate.sh`): `W_CAST_KIND` records the explicit cast
  form (1 C-style, 2 `static_cast`, 3 `reinterpret_cast`, 4 `const_cast`,
  5 `dynamic_cast`) and `pu_cpp_cast`/`pu_dynamic_cast` save/restore the
  target type and cast kind across nested operand casts.  `px_cast_stack`
  enforces `ptr_const_check` for implicit conversions and
  `static_cast`/`reinterpret_cast`/`dynamic_cast` while C-style casts and
  `const_cast` may add or remove const; `reinterpret_cast` may change
  member-function-pointer constness like the host compiler while
  `static_cast` rejects both mfp const directions.  `ref_cast_const_check`
  rejects `static_cast`/`reinterpret_cast`/`dynamic_cast` binding a non-const
  reference to a const lvalue; `emit_ref_cast_result` and the dynamic
  reference path update `W_LCONST` from the target referent so `const_cast`/
  C-style reference results regain mutation while const reference results
  stay read-only.  `dynamic_cast` pointer paths enforce `ptr_const_check`
  before the runtime hierarchy check.  Positive coverage includes
  `static_cast`/`reinterpret_cast` const addition, `const_cast`/C-style
  pointer and reference const removal with mutation, `static_cast` const
  reference, `reinterpret_cast`/C-style mfp const changes, `dynamic_cast`
  const pointer/reference, nested casts, clang++ parity and native x86-64.
  Negatives cover `!C000B` `static_cast`/`reinterpret_cast`/`dynamic_cast`
  const drops and illegal deeper const addition, reference const drops,
  `static_cast` mfp const mismatches, const reference cast mutation, and
  nested `static_cast` const drops.  Limits: `const_cast` target/source
  validation landed in a later slice.

- **Implicit operator-expression receiver constness**
  (`tools/ncc_cpp_opconst_gate.sh`): operator dispatch propagates receiver
  constness into `W_MT_RCCONST` (and receiver lvalue state into
  `W_OPJ_LLVAL`) instead of resetting it in `op_lookup_method`; binary
  operators save left-operand constness across RHS parsing via
  `W_PB_LCONST`/`W_PB_LLVAL`; unary, subscript, postfix, logical and
  `operator->` paths save/restore receiver constness and lvalue state; simple
  and compound assignment force a non-const receiver.  Typed method lookup
  then filters non-const operator overloads on const receivers and prefers
  non-const overloads on non-const receivers, so binary, unary, subscript,
  call, logical and postfix operators select the const/non-const overload
  matching the receiver across objects, references and dereferenced const
  pointers.  Unary and binary member operator emission also handles far
  `(low,high)` receiver pairs, and unary `+`/`-`/`~` report `!C0045` when no
  operator or conversion is available after a const-receiver lookup.  New
  scratch words `W_OPJ_LLVAL`/`W_OPJ_LCONST`/`W_PB_LCONST` use
  `0xF0F0C-0xF0F0E`.  Positive coverage includes const/non-const binary,
  unary, subscript, call, logical and postfix selection on
  objects/references/pointers, explicit member operator calls, prefix
  increment, `operator->` const selection, clang++ parity and native x86-64.
  Negatives cover `!C0045`/`!C0048` non-const operator rejection on const
  objects/references/pointers and `!C000B` mutation through a const
  `operator->` result.  Limits: `const_cast` target/source validation landed
  in a later slice; non-member operator overload ranking edge cases
  remain; function-pointer signature compatibility landed in the next slice.

- **Function-pointer signature compatibility and overload matching**
  (`tools/ncc_cpp_fpsig_gate.sh`): `ty_func_from_sym` builds a `TY_FUNC`
  carrying return type and explicit `SY_ARG` parameter types for free and
  builtin function designators (previously function-designator pointer types
  carried an empty parameter table).  `funcptr_conv_check` compares
  pointer-to-function signatures through `ty_func_same` (return type,
  parameter count/types, const flag); `ty_match_score` ranks matching
  function-pointer parameters exact and rejects mismatched signatures, so
  overloaded functions taking distinct function-pointer signatures select the
  matching overload in either declaration order.  `px_cast_stack` enforces
  matching signatures for implicit conversions and `static_cast` (`!C0048`)
  with the deferred tentative-call diagnostic code stored in `NCC_PTRERR` and
  emitted by `pp_args_no_resolve`; C-style and `reinterpret_cast` may retype
  function pointers and null pointer initialization remains allowed.  Positive
  coverage includes overloaded function-pointer selection both orders,
  multi-argument overloads, local/global pointer copying, call arguments,
  return values, typedef parameters, reinterpret/C-style retyping, null
  initialization, `reinterpret_cast` to integer, clang++ parity and native
  x86-64.  Negatives cover `!C0048` mismatched function-pointer init,
  assignment, call argument, return, `static_cast`, return type, arity,
  parameter type, variable argument, and void-arity mismatches.  Limits: variadic and noexcept function-pointer distinctions landed in later slices; nested/multi-level
  function-pointer declarations/parameters landed in a later slice;
  `const_cast` target/source validation landed in a later slice.

- **Conversion-operator receiver constness**
  (`tools/ncc_cpp_convconst_gate.sh`): `mt_lookup_conv` resolves conversion
  operator names while preserving `W_MT_RCCONST` and applying the receiver
  constness captured in `W_CV_RCCONST`; `sym_find_tok_cv` filters matching
  method symbols when `W_MT_RCCONST` is 2 (non-const receiver prefers
  non-const/static candidates and falls back to const-only candidates) or 3
  (const receiver accepts only const or static methods), leaving normal
  method lookup unchanged.  `try_user_conv_op` saves/sets `W_CV_RCCONST`
  from the source lvalue constness and reports `!C0048` when a const
  receiver only matched non-const conversion operators;
  `px_conv_bool_class`, switch-condition conversion and built-in operator
  conversion scans save/set/restore receiver constness and use
  `mt_lookup_conv`.  New scratch words `W_CV_RCCONST` (0xF0F0F) and
  `W_CV_CONSTMIS` (0xF0F7F) track lookup context and skipped candidates.
  Positive coverage includes const/non-const conversion operators in both
  declaration orders across copy-initialization, casts, function arguments,
  returns, assignment, built-in operators, references/pointers, logical and
  switch conversion, explicit conversion operators, reference conversion
  operators, const-only operators on non-const objects, clang++ parity and
  native x86-64.  Negatives cover `!C0048` non-const conversion operators
  on const receivers in copy-init/cast/argument/return/ref/pointer/explicit
  contexts, `!C0058` private const operator, `!C0045` built-in/logical/
  switch conversion rejection, `!C005D` implicit explicit operator, and
  `!C0048` private non-const-only operator.  Limits: conversion operators
  returning class types requiring chained user conversions remain limited;
  conversion-operator scoring during overload ranking landed in the next
  slice.

- **Conversion-operator receiver constness in overload ranking**
  (`tools/ncc_cpp_convscore_gate.sh`): `ty_convop_score` accepts receiver
  constness in r3, normalizes it into `W_CV_RCCONST`, saves/restores the
  previous value, and uses `mt_lookup_conv` for its synthesized
  conversion-operator probes.  `ty_match_score` passes decoded
  `W_TMS_CONST`, so call-overload ranking only considers conversion
  operators const-compatible with the argument; operator-argument scoring
  call sites pass unknown context (2) and leave `W_TMS_REFQ` untouched.
  Valid conversion sequences on non-const receivers using non-const
  conversion operators set a +1 cv preference in `W_TMS_REFQ` for overload
  tie-breaking, while const receivers/const operators stay at zero.
  Positive coverage includes const/non-const conversion operators in both
  declaration orders and swapped result types across overloaded functions,
  const/non-const references and pointer dereferences, same-const
  conversion-result targets, clang++ parity and native x86-64.  Negatives
  cover `!C0048` non-const conversion operators on const receivers in
  overloaded and single-candidate calls, `!C0058` private const conversion
  operator, and `!C005D` explicit const operator used implicitly in call
  overload conversion.  Limits: conversion operators returning class types
  requiring chained user conversions remain limited; operator-argument
  constness, value-category ranking and far-lvalue class arguments landed in
  later slices.

- **`const_cast` target and source validation**
  (`tools/ncc_cpp_constcast_gate.sh`): `constcast_validate` runs for
  `W_CAST_KIND == 4` after parsing the cast operand and enforces the C++17
  target category: pointer or reference to an object type (pointer to `void`
  accepted; pointer/reference to function rejected) or pointer to data member.
  Function pointers, references to functions, member-function-pointer values
  and scalar/class targets are rejected with `!C000B`.  `ty_constcast_same`
  recursively compares source and target structure ignoring cv-qualification
  and reference kind through pointer/reference/array layers and compares
  function/member-function-pointer signatures, rejecting mismatched pointee,
  class or function types and function/member-function-pointer sources with
  `!C000B` while preserving valid same-type pointer/reference/data-member-
  pointer const casts.  Positive coverage includes pointer/reference const
  removal with mutation, pointer/reference const addition, `void*` const
  removal, data-member-pointer cast, clang++ parity and native x86-64.
  Negatives cover `!C000B` member-function-pointer targets (changing and
  preserving method constness), function-pointer target, function-pointer
  source to object pointer, member-function-pointer source to `void*`, scalar
  target, unrelated class pointer cast and `void*`/`int*` mismatch.  The legacy
  operator/cast-spelling self-test now uses a valid `const_cast<int&>`
  reference instead of an ill-formed scalar target.  Limits: nested/multi-
  level function-pointer declarations/parameters landed in the next slice;
  top-level const function-pointer declarators, direct call syntax through
  reference bindings, and inline function-address arguments to indirect calls
  remain parser-limited.

- **Multi-level and nested function-pointer declarators**
  (`tools/ncc_cpp_fpnested_gate.sh`): `p_funcptr_type` and
  `p_funcptr_param_list` parse parenthesized function/member-function-pointer
  declarators with multiple pointer layers, optional lvalue/rvalue reference
  wrapping and nested function-pointer parameter types; each parameter list
  collects its types on the parser stack and copies them contiguously to the
  `NCC_FPTYPES` arena after any nested parameter arrays, preserving outer
  signature parameter pointers.  `p_cast_type` reuses the abstract parser and
  `p_funcptr_decl` counts pointer layers/reference modes for local/global/
  typedef declarations while `p_funcptr_init` initializes
  reference-to-function-pointer declarations through `p_ref_init_value`.
  `ty_fp_chain_depth`, `ty_fp_chain_func` and `ty_fp_chain_cmp` compare
  function-pointer chains by pointer depth and terminal signature;
  `funcptr_conv_check` and `ty_match_score` use structural matching across
  nested levels, and `ty_func_same` compares structurally equal
  function-pointer return/parameter types recursively.  Reference binding and
  `ref_arg_lvalue_convert` accept structurally matching function-pointer
  chains as the same type without materializing temporaries.  Positive
  coverage includes multi-level pointer declarations/calls, nested
  function-pointer parameters in declarations/parameters/casts/typedefs,
  overload selection between nested pointer signatures, reference-to-
  function-pointer initialization/mutation/argument binding, `const_cast` to a
  function-pointer reference, clang++/g++ parity and native x86-64.  Negatives
  cover `!C0048` mismatched nested pointer init/assignment/parameter/argument/
  `static_cast`/depth/return types and `!C0054` non-const reference binding to
  a function-pointer temporary.  Limits: direct call syntax through
  reference-to-function-pointer bindings and inline function-address arguments
  to indirect calls landed in the next slice; const function-pointer
  declarators and variadic/noexcept distinctions landed in later slices.

- **Indirect calls through function-pointer references and preserved callee
  symbols** (`tools/ncc_cpp_fpindirect_gate.sh`): `pp_call_fp` detects
  references to function-pointer symbols (including reference parameters and
  aliases), materializes the reference slot as a far lvalue of the
  pointer-to-function type (slot address, pointee load via `px_emit_load`,
  `W_LVAL=2`) and delegates postfix parsing to `p_postfix_loop` so direct
  `r(...)` calls use the generic indirect-call path.  `W_FP_CALLSYM`
  (`0xF0A36`) saves the indirect callee symbol before argument parsing and
  `pp_callv_emit` uses it instead of `W_FPSYM`, so evaluating an inline
  function address argument (`&g`) through the function-designator value path
  no longer redirects the call to the argument's symbol.  Positive coverage
  includes direct calls through local and parameter function-pointer
  references, mutation through a reference updating the callee, inline
  function-address arguments to indirect calls including nested function-
  pointer parameters, clang++/g++ parity and native x86-64.  Negatives cover
  `!C0008` direct calls through references to non-function pointers,
  pointer-to-pointer-to-function values and `int` references, plus `!C0048`
  wrong-signature inline function address passed to an indirect call.  Limits:
  const function-pointer declarators and variadic/noexcept distinctions landed
  in later slices.

- **Const-qualified function and member-function pointer declarators**
  (`tools/ncc_cpp_fpconst_gate.sh`): `p_funcptr_decl` consumes pointer-object
  cv qualifiers (`const`/`volatile`/`restrict`) after the pointer layers and
  before optional reference/name, records object constness in `W_FP_OBJ_CONST`
  (`0xF0A37`) and marks non-typedef function/member-function pointer symbols
  with the `SY_USED` const bit; `p_funcptr_type` consumes the same qualifiers
  in abstract cast/nested-parameter declarators.  Existing const-lvalue
  assignment enforcement rejects mutation of const local, global, parameter
  and member function-pointer objects and const references to function
  pointers with `!C000B`, while calls and reads remain valid.  Positive
  coverage includes const local/global/parameter/member pointer calls, pointer
  comparison, `static_cast` to a const function-pointer type, const reference
  to a function pointer, clang++/g++ parity and native x86-64.  Negatives cover
  `!C000B` assignment to const local/global/parameter/member function pointers,
  null assignment and assignment through a const reference.  Limits: inner
  pointer-layer cv qualifiers (`int (*const *pp)(int)`) and preserved
  top-level const typedef aliases landed in later slices; general
  object-pointer top-level const enforcement landed in the next slice;
  variadic/noexcept distinctions landed in later slices.

- **Top-level const object-pointer declaration enforcement**
  (`tools/ncc_cpp_ptrconstobj_gate.sh`): `px_decl_mark` now treats the
  `W_TCONST` qualifier left after `p_ptr_suffix` as the declared top-level
  const value for identifiers instead of using only leading declaration const
  and excluding pointer kinds.  Because `p_ptr_suffix` already captures
  pointee constness per pointer layer and resets `W_TCONST` at each star,
  local, global and parameter pointer declarations (`int* const p`,
  `const int* const p`), const references to pointers (`int* const& r`) and
  scalar/const-reference declarations get the same `px_const_sym`/`SY_USED`
  const mark, while pointer-to-const objects (`const int* p`) remain
  retargetable and const pointee assignments still behave as before.  Inner
  const pointer layers (`int* const* pp`) continue to be represented through
  the pointer type sign and dereference constness.  Positive coverage includes
  local/global/parameter const pointer calls and pointee writes, const pointer
  references, pointer-to-const retargeting, const pointer-to-const reads,
  pointer-to-const-pointer dereference reads, clang++/g++ parity and native
  x86-64.  Negatives cover `!C000B` assignment to const local/global/parameter
  pointers, assignment through a const reference to a pointer, const pointer-
  to-const reassignment and writing through a const inner pointer layer.
  Limits: top-level const data members in structs/classes landed in the next
  slice; inner pointer-layer cv qualifiers in function-pointer declarators and
  const pointer typedef aliases landed in later slices; variadic/noexcept
  distinctions landed in later slices.

- **Const-qualified data members and member-access constness**
  (`tools/ncc_cpp_memberconst_gate.sh`): `pss_mem_name` and `pss_static_go`
  mark data-member symbols with the `SY_USED` const bit when `W_TCONST` after
  `p_ptr_suffix` is set; `member_search` records the matched member's const
  flag in `W_MS_MCONST` (`0xF0A38`) and `p_member_lookup` resets it.
  `pxf_dot`/`pxf_arrow` data-member paths, static member paths and
  `pp_bare_member` combine member constness with receiver/method constness
  (`W_M_CONST`), so assigning a const scalar/pointer member through `.`,
  `->`, references, inherited members or method bodies reports `!C000B`,
  while reads, writes through a const pointer member to a non-const pointee
  and constructor initialization remain valid.  A `const` method mutating a
  non-const member through bare member syntax is also rejected.  Positive
  coverage includes const scalar/pointer member reads and pointee writes via
  dot/arrow, inherited const members, const method reads, static const
  pointer member reads, clang++/g++ parity and native x86-64.  Negatives cover
  `!C000B` assignment to const scalar/pointer members via dot/arrow, inherited
  const pointer member, non-const method writing a const member and const
  method writing a non-const member.  Limits: inner pointer-layer cv
  qualifiers in function-pointer declarators landed in the next slice; const
  pointer typedef aliases and variadic/noexcept distinctions landed in later
  slices.

- **Inner pointer-layer cv qualifiers in function-pointer declarators**
  (`tools/ncc_cpp_fpcv_gate.sh`): `p_fp_ptr_quals` consumes optional
  `const`/`volatile`/`restrict` qualifiers after each pointer star and reports
  whether const appeared.  `p_funcptr_decl` records per-layer const bits in
  `W_FP_DECMASK`/`W_FP_DECBIT` (`0xF0A39`/`0xF0A3A`), keeps the total pointer
  layer count in `W_FP_STARS`, wraps the base function/member-function-pointer
  layer then builds each outer pointer layer with `ty_ptr_const` when the
  previous inner pointer layer is const (otherwise `ty_ptr`), and keeps only
  the outermost layer's qualifier in `W_FP_OBJ_CONST` for top-level symbol
  const marking.  `p_funcptr_type` performs the same per-layer build with
  `W_FP_TCMASK`/`W_FP_TCBIT` (`0xF0A3B`/`0xF0A3C`), saving/restoring both
  globals around recursive `p_funcptr_param_list` calls so nested parameter
  declarators do not clobber outer cv layers.  Inner const pointer layers
  integrate with existing pointer-const conversion checking, so mutating
  `*pp`, dropping inner constness or reassigning a top-level const double
  pointer reports `!C000B`, while `(**pp)` calls and mutations through a
  non-const inner pointer remain valid.  Positive coverage includes
  pointer-to-const-pointer function pointer reads/calls, top-level const
  double pointers, multi-layer const, typedef/cast/parameter forms,
  non-const inner pointer retargeting with updated call results, clang++/g++
  parity and native x86-64.  Negatives cover `!C000B` mutation of inner const
  pointers, top-level const double pointer, deeper inner const, typedef inner
  const, implicit inner-const drop and parameter inner-const mutation.
  Limits: typedef aliases whose alias itself carries top-level const landed
  in the next slice; noexcept-qualified and variadic function-pointer types
  landed in later slices; parameterized-noexcept distinction remains.

- **Top-level const propagation through typedef aliases**
  (`tools/ncc_cpp_typedefconst_gate.sh`): local typedefs (`pd_typedef`),
  file-scope typedefs (`pde_typedef`) and function/member-function-pointer
  typedefs (`p_funcptr_decl` typedef branch) mark their `SK_TYPE` symbols with
  the `SY_USED` const bit when the declared alias has top-level const;
  file-scope `pde_typedef` sets `W_MARK_CONST` from trailing `W_TCONST` before
  `px_const_sym` because global typedefs bypass `px_decl_mark`.  `p_typespec`
  typedef lookup propagates a typedef symbol's const bit into `W_TCONST`, so
  existing `p_ptr_suffix`/`px_decl_mark` marking makes variables, parameters
  and members declared through const aliases const, and pointer stars over a
  const typedef pointer build an inner const pointer layer via
  `ty_ptr_const`.  Pointer-to-const typedef aliases (`typedef const int* CP`)
  remain mutable pointers, and non-const typedef aliases remain mutable.
  Positive coverage includes const scalar/pointer/function/member-function-
  pointer typedefs declared locally and globally, pointee writes through
  const typedef pointers, pointer-to-const-pointer typedef reads, calls
  through typedef function and member-function pointers, clang++/g++ parity
  and native x86-64.  Negatives cover `!C000B` assignment to const typedef
  scalars, local/global const pointer typedef variables, pointers to const
  typedef pointers, function-pointer typedef reassignment and member-function-
  pointer typedef reassignment.  Limits: noexcept-qualified and variadic
  function-pointer types landed in later slices; parameterized-noexcept
  distinction remains.

- **Noexcept-qualified function and member-function pointer types**
  (`tools/ncc_cpp_noexcept_gate.sh`): `TY_FUNC` `TY_SIGN` bit 2 records
  noexcept; `ty_func_is_noexcept`/`ty_func_set_noexcept` access it and
  `ty_func_same` compares it.  `p_func` initializes `W_M_NOEXC` (`0xF0A3E`),
  `pfu_spec_noexc` sets the flag for trailing `noexcept`, and the
  `pfu_spec_done` stamp propagation sets `SY_USED` bit `0x00800000` on
  function/method symbols; `ty_func_from_sym`/`ty_func_from_method` copy that
  bit into constructed function types.  `p_funcptr_decl`/`p_funcptr_type`
  parse optional trailing `noexcept` (recorded in `W_FP_NOEXC`, `0xF0A3D`) on
  function-pointer/member-pointer declarators, typedefs, parameters and cast
  type-ids.  `ty_func_noexc_rel`, `ty_fp_chain_conv` and `ty_mfunc_conv`
  implement directional noexcept conversion: removing noexcept (source
  noexcept to non-noexcept target) is allowed and ranked below an exact match
  (score 50 vs 100) in overload selection, while adding noexcept is rejected;
  `ptr_const_check` applies the same directional noexcept rule to
  member-function-pointer implicit/static conversions, while reinterpret and
  C-style casts may still retype.  Positive coverage includes noexcept free
  function prototypes/definitions, inline and out-of-line noexcept methods,
  function/member-function pointer declarations, typedefs and parameters,
  noexcept-removal assignment and `static_cast`, overload selection between
  throwing and noexcept function/member pointers, clang++/g++ parity and
  native x86-64.  Negatives cover `!C0048` adding noexcept in function-pointer
  init/assignment/`static_cast`/call argument/typedef and `!C000B` adding
  noexcept to member-function pointers in init and assignment.  Limits:
  variadic (`...`) function-pointer distinction landed in a later slice;
  parameterized `noexcept(expr)`/`noexcept(false)` specifications remain.

- **Operator-argument conversion constness**
  (`tools/ncc_cpp_opargconst_gate.sh`): `p_binop` saves the right operand
  constness in `W_PB_RCONST` (`0xF0A3F`) and separates it from the left
  constness saved during expression parsing; `p_assign` saves compound-
  assignment RHS constness in `W_PCS_RCONST` (`0xF0A07`), unary/postfix
  lookup saves LHS constness in `W_OPJ_LCONST`, and `operator[]` saves index
  constness in `W_OPJ_ICONST` (`0xF0A08`).  `op_arg_enc` encodes operand
  types for operator candidate lookup into `NCC_OPARGQ` using the
  `ty_match_score` present/const-lvalue bits so const/non-const reference
  parameters and conversion-operator sequences rank correctly in both free
  and member operator overloads.  `op_free_arg_conv` receives the operand
  constness in r3/`W_OFA_CONST` (`0xF0A4C`), forwards it to
  `op_class_conv_to`/`ty_convop_score`, rejects const lvalues binding
  non-const/rvalue references in `op_free_arg_kind`, while existence probes
  pass unknown context (2).  `op_cast_arg` saves/sets `W_LCONST` from
  `W_OCA_CONST` (`0xF0A4D`) around `px_cast_stack` so conversion-operator
  emission picks the same const/non-const overload, and `p_binop` restores
  saved operand constness before its built-in `px_op_convert_class` fallback.
  Positive coverage includes free binary/unary operator arguments and
  conversion-operator selection with intervening scalar variables, member
  operator RHS conversions, built-in conversion operators and unary minus,
  free/member reference-overload ranking, `operator[]` index conversions,
  member/free compound-assignment RHS conversions, clang++/g++ parity and
  native x86-64.  Negatives cover `!C0045` rejecting const objects with only
  non-const conversion operators in free binary, right-class, member,
  subscript, member-compound and free-compound contexts, non-const reference
  overloads on const operands, and non-const member operators on const
  receivers.  Limits: value-category ranking landed in a later slice; logical-operator
  value-category ranking, postfix receiver ref-qualification and chained user
  conversions remain limited.

- **Variadic function and member-function pointer types**
  (`tools/ncc_cpp_fpvariadic_gate.sh`): `TY_FUNC` `TY_SIGN` bit 4 marks a
  variadic parameter list; `ty_func_is_variadic`/`ty_func_set_variadic`
  access it and `ty_func_same` compares it, so function-pointer signature
  compatibility and overload matching reject variadic/non-variadic
  mismatches.  `p_funcptr_param_list` accepts `...` (three `P_DOT` tokens),
  records an ellipsis marker in its parameter stack, skips the marker while
  copying parameter types into `W_FPTYPEP`, and returns the variadic flag in
  r2; `p_funcptr_type`/`p_funcptr_decl` save it in `W_FP_VAR` (`0xF0A09`)
  and set the function type flag.  The struct member function-pointer parser
  accepts ellipses via `W_FP_MEMVAR` (`0xF0A0A`).
  `ty_func_from_sym`/`ty_func_from_method` propagate the `SY_OFF` variadic
  flag from function and method symbols; `method_sig_match` requires the
  expected function type's variadic flag to match the method symbol;
  `ptr_const_check` compares variadic flags on member-function-pointer
  conversions.  `px_arg_cast` promotes extra `float` arguments to `double`
  for indirect variadic function-pointer calls.  Positive coverage includes
  variadic function pointers in local/global/typedef/parameter/cast forms,
  variadic/non-variadic pointer overload selection, `static_cast` type-ids,
  static and non-static member-function pointers, inline and out-of-line
  methods, `va_arg` double extraction after an indirect float argument,
  C-style pointer retyping, clang++/g++ parity and native x86-64.  Negatives
  cover `!C0048` variadic/non-variadic pointer mismatches in
  init/assignment/`static_cast`/call argument/return/typedef/static-method
  contexts and `!C000B` mismatched member-function-pointer variable
  assignments in both directions.  Limits: parameterized
  `noexcept(expr)`/`noexcept(false)` specifications, function-pointer field
  member assignment beyond the existing field path, and variadic templates
  remain.

- **Operator-argument rvalue-category ranking**
  (`tools/ncc_cpp_oprvalue_gate.sh`): parser binary levels recompute
  `W_ARG_RVAL` before operand conversions, save the left category on the
  parser stack, pass it to `p_binop` in r6, and refresh `W_ARG_RVAL` after
  each `p_binop`; `p_binop` records left/right categories in `W_PB_LCAT`/
  `W_PB_RCAT` (`0xF0A0B`/`0xF0A0C`) and ignores stale lvalue constness on
  rvalue class temporaries.  Unary lookup recomputes the operand category
  into `W_OPJ_LRV` (`0xF0A0D`), compound assignment saves the RHS category
  in `W_PCS_RVAL` (`0xF0A0E`), and `operator[]` saves the receiver category
  in a frame slot and the index category in `W_OPJ_IRVAL` (`0xF0A0F`).
  `op_arg_enc` marks rvalue arguments with bit31+bit30 and const lvalues
  with bit29+bit30, so `ty_match_score` rejects rvalues binding non-const
  lvalue references, accepts rvalue references, and ranks `T&`/`const T&`/
  `T&&` overloads by value category.  `op_free_arg_conv` receives category in
  r4/`W_OFA_RVAL` (`0xF0A16`); `op_free_arg_kind` rejects rvalue-to-non-const
  lvalue-reference and lvalue-to-rvalue-reference bindings while unknown
  probes use 2.  `op_lookup_method` reads `W_OPJ_RVCAT` (`0xF0A17`) into
  `W_MT_RVCUR` so member operators use ref-qualifier filtering.  Positive
  coverage includes free binary/unary operators with `T&`, `const T&` and
  `T&&` overloads, RHS class references with lvalues/temporaries/function
  returns/nested binary results, member receiver `&`/`&&` binary/unary/
  subscript operators, conversion-operator const versus rvalue selection,
  member/free compound-assignment RHS references, clang++/g++ parity and
  native x86-64.  Negatives cover `!C0045` rejecting rvalue-to-`T&` and
  lvalue-to-`T&&` bindings in free binary/unary, member RHS, member receiver
  ref-qualified binary/unary/subscript and compound-assignment paths.  Limits:
  logical `&&`/`||` operand value-category ranking, postfix receiver
  ref-qualification and chained user conversions remain.

- **Far-lvalue class arguments and operands**
  (`tools/ncc_cpp_farlval_gate.sh`): `op_drop_far_value` reduces a far
  lvalue class/union address pair on the eval stack to a one-word object
  address by emitting `I_POP` for its high word.  `pp_arg_normrv` collapses
  far pairs after `px_arg_cast` for by-value class/union parameters (free and
  indirect function calls); `mt_args_emit` records far-class first-pass
  arguments in `NCC_MARGFAR` (`2073740`) per call depth, forces argument
  reparse in `mcr_chk`, and collapses far pairs in `mcr_cast_skip` before
  `mt_words` while preserving reference parameters.  Free binary/unary
  operator emission (`tob_free_emit`/`tou_free_emit`), member operator RHS
  emission (`tob_member_found`), compound-assignment RHS stashing
  (`p_assign`) and `operator[]` index stashing (`pxf_index_class`, saving
  index lvalue state in `W_OPJ_ILVAL` `0xF0A18`, including its pointer
  fallback path) collapse far class operands while preserving far receiver
  hidden-this pairs for member calls.  Positive coverage includes
  reference-variable, dereferenced-pointer and array-element far lvalues
  passed to free/member by-value and reference class parameters, overload
  ranking, constructor and indirect function-pointer calls, free
  binary/unary operators with by-value/reference/conversion overloads,
  member operator RHS and subscript arguments, member/free compound
  assignment, clang++/g++ parity and native x86-64.  Negatives cover
  `!C0055` const far-lvalue to non-const reference binding in
  free/member/function-pointer calls and rvalue temporary arguments, plus
  `!C0045` const far-lvalue rejection for free unary/binary and member
  RHS/subscript non-const reference operator overloads.  Limits: far-lvalue
  handling in `operator->`, postfix operators and member-function-pointer
  calls with by-value class operands remains limited.

- **Class-scoped typedef aliases** (`tools/ncc_cpp_clstype_gate.sh`):
  `struct`/`class`/`union` bodies accept `typedef` declarations (scalar,
  pointer, const-qualified, array, comma-list and class-type aliases) and
  create fresh `SK_MEMBER` alias symbols marked with `SY_USED_CTYPE`
  (`0x00400000`) in `SY_USED`, owner class type in `SY_NP`, access in
  `SY_CLS`, top-level const in the `SY_USED` const bit, and alias
  type/size in `SY_TYPE`/`SY_SIZE`.  `class_type_lookup`/`ctype_search_rec`
  search direct aliases then the base graph; direct aliases hide base
  aliases, ambiguous inherited aliases report `!C005B` (`91`), and
  `effective_member_access` plus friend/derived rules report inaccessible
  aliases as `!C0058` (`88`).  `p_typespec` resolves block-scope typedefs,
  then class-scoped aliases (`W_CURTHIS` in methods or `W_STRUCTID` in class
  bodies), then file-scope types; `p_is_type`/`p_type_start_probe` and
  `p_qual_type_ahead` recognize qualified `Class::Type` and class-scope
  aliases without consuming input.  `p_method_define` exposes the method
  class while parsing parameter types, out-of-line conversion operators
  parse their return type in class scope, and qualified/unqualified
  functional casts (`Class::Type(...)`, `Type(...)`), C-style/`static_cast`
  casts, `sizeof` and `typeid` probes resolve alias types.  Positive
  coverage includes class-body data/return/parameter/array/pointer aliases,
  inline and out-of-line methods, constructors, static data members,
  conversion operators, class-type aliases and functional casts, qualified
  and unqualified aliases in locals/globals/typedefs, casts/`sizeof`,
  inherited/derived aliases, alias hiding, global/local shadowing,
  private/protected/friend access, const propagation, clang++/g++ parity and
  native x86-64.  Negatives cover `!C0058` private/protected aliases outside
  their class and in derived/unrelated/private-inheritance contexts,
  `!C0048` missing aliases, `!C005B` ambiguous inherited aliases and
  `!C000B` const alias/pointer/pointee/member/qualified-const mutation.
  Limits: `using` type-alias declarations and class-scoped function-pointer/
  member-pointer typedef declarators, base-clause aliases and non-pointer
  function typedef declarators landed in later slices; nested-class
  enclosing-scope lookup landed in the next nested-class slice.

- **`using` type-alias declarations** (`tools/ncc_cpp_using_gate.sh`):
  contextual `using Name = type-id;` declarations are recognized at file,
  block and class scope by `using_decl_ahead` (`using` remains an identifier
  token matched by text) and parsed by `p_using_alias_parse`.  The alias
  type-id is parsed through `p_cast_type`, covering scalar, pointer,
  reference, array, function-pointer, member-function-pointer and class-type
  aliases; a fresh `SK_TYPE` symbol is created at block/global scope or a
  fresh `SK_MEMBER` alias symbol (`SY_USED_CTYPE`, owner `SY_NP`, access
  `SY_CLS`) at class scope, with alias type/size and top-level const
  propagation through the `SY_USED` const bit.  `sym_find_tok` now enforces
  block-scope visibility for `SK_TYPE` symbols so nested/local aliases shadow
  outer/global/class aliases without leaking after their scope exits, and
  `p_typespec`/functional-cast/cast/`sizeof` resolution automatically uses
  `using` aliases like typedef aliases (including qualified `Class::Alias`,
  inheritance/hiding/shadowing and access/friend rules).  Positive coverage
  includes global/block/class using aliases, scalar/pointer/reference/array/
  function-pointer/member-pointer/class-type targets, out-of-line methods/
  constructors/static data/conversion operators, class methods declared
  before aliases, functional casts/C-style/`static_cast`/`sizeof`,
  inheritance/alias hiding/global/local shadowing, private/protected/friend
  access, const propagation, clang++/g++ parity and native x86-64.  Negatives
  cover `!C0058` access failures, `!C0048` missing aliases, `!C005B` ambiguous
  inherited aliases and `!C000B` const alias/pointer/pointee/member/qualified-
  const mutation.  Limits: using-declarations (`using Base::member;`),
  using-directives/namespaces, alias templates and local-class definitions
  remain unsupported.

- **Class function-pointer typedefs and base-clause aliases**
  (`tools/ncc_cpp_clsfuncbase_gate.sh`): class bodies route `typedef Ret
  (*name)(args)` and `typedef Ret (Class::*name)(args)` declarations through
  `p_funcptr_decl` class-alias mode 3 (`W_FPGLOBAL=3`), creating fresh
  `SK_MEMBER` alias symbols marked `SY_USED_CTYPE` with owner `SY_NP`, access
  `SY_CLS`, top-level const and alias type/size while skipping storage
  allocation; inherited/qualified aliases resolve through
  `class_type_lookup`.  `pss_base_ty` accepts qualified class-scoped
  typedef/using aliases (`Class::Base`) via `pts_qual_alias_try`, preserving
  the base type across token advancement for single/multiple base lists, and
  constructor mem-initializer scanning/emission (`ctor_item_base_index`,
  `ctor_base_name_skip`, `ctor_base_init_scan`, `ctor_base_init_emit_all`)
  recognize simple and qualified alias base spellings with `(`/`{` arguments.
  Positive coverage includes class-scoped function-pointer and
  member-function-pointer typedef aliases, inheritance and qualified use,
  out-of-line methods with function-pointer alias parameters, base clauses
  via typedef/using/class-scoped aliases, single/multiple bases, constructor
  initializer lists using alias spellings, base-reference conversions,
  clang++/g++ parity and native x86-64.  Negatives cover `!C0058` private
  function-/member-pointer class aliases outside or in derived declarations
  and private base alias clauses, `!C000B` const function-pointer alias
  reassignment, `!C0048` missing base aliases and mismatched function-pointer
  typedef initialization, and `!C005B` ambiguous inherited base aliases.
  Limits: non-pointer function typedef declarators and nested-class
  enclosing-scope lookup landed in later slices; using-declarations/
  directives and alias templates remain unsupported; local block-scope types
  landed in the local-type slice below.

- **Non-pointer function type typedef and using aliases**
  (`tools/ncc_cpp_fntype_gate.sh`): `p_func_type_from_params` builds a
  `TY_FUNC` type from a parameter list parsed by `p_funcptr_param_list`
  through `ty_func`/`ty_func_set_params` (preserving variadic markers) using
  the parameter-type arena.  Local (`pd_typedef`), global (`pde_typedef`),
  class (`pss_typedef_one`) and `using` (`p_using_alias_parse`) alias paths
  detect a following `(` after the alias name/type and create a function type
  alias instead of suffixing an array; `pd_ident` routes typedef declarations
  before block-scope function-prototype detection so local function typedefs
  are created as aliases.  Function type aliases compose with pointer
  declarators (`Fn*`, `Fn**`), qualified and inherited class aliases, method
  parameters/return types, variadic parameter lists and existing
  function-pointer signature/access diagnostics.  Positive coverage includes
  global/local/class/using function typedefs, named parameters, variadic
  function typedefs, function pointers to function aliases, pointer-to-pointer
  indirect calls, functions returning function pointers, out-of-line methods
  with qualified alias parameters, inherited aliases, nested function typedef
  parameter lists (`ApplyFn(Fn*, int)`), clang++/g++ parity and native
  x86-64.  Negatives cover `!C0058` private function typedef aliases outside/
  derived/unrelated, `!C005B` ambiguous inherited function typedefs and
  `!C0048` missing, parameter-/return-/variadic-mismatched and using-alias-
  mismatched function pointer initializations.  Limits: `noexcept`/
  ref-qualified non-pointer function types, using-declarations/directives and
  alias templates remain unsupported; nested-class enclosing-scope lookup and
  local block-scope types landed in later slices.

- **Nested class declarations and enclosing-scope lookup**
  (`tools/ncc_cpp_nestedtype_gate.sh`): class-keyed declarations inside a
  class member-specification register the tag as a nested class rather than a
  namespace/local `SK_TYPE` tag or an anonymous data member.
  `pss_nested_tag_sym` creates/reuses an incomplete or defined nested type
  and a fresh `SK_MEMBER` alias symbol marked `SY_USED_CTYPE|SY_USED_CLSTAG`
  with owner in `SY_NP`, member access in `SY_CLS`, alias type/size and no
  storage; forward declarations and later definitions share one nested type,
  and `pss_mem_go` skips the declaration semicolon instead of adding a
  member.  Struct/union type entries store the enclosing class link in
  `TY_COUNT`; `class_type_lookup_chain`, `class_type_find_raw_chain`,
  `qual_first_sym_raw` and `qual_first_sym_lookup` walk class/enclosing
  scopes for unqualified type resolution (`p_typespec`, `p_is_type`,
  functional casts) and first qualifier names; `class_is_enclosed_by`
  extends `ctype_access_check` so nested classes have enclosing-class access
  rights while private/protected nested types remain access-controlled
  outside.  Qualified type probes/parsers (`class_qual_type_probe`,
  `pts_qual_alias_try`) and expression qualification (`pp_qualified`) follow
  chained `A::B::C` names including static data/member calls, functional
  casts, nested type scopes and class-scoped first qualifiers; out-of-line
  nested method and static-data definitions use the same chained qualifier
  resolution in `pde_name`.  Unqualified/qualified nested base-clause lookup
  (`pss_base_plain`, `pss_base_ty`) and constructor mem-initializer base
  helpers (`ctor_base_init_head`, `ctor_item_base_index`,
  `ctor_base_name_skip`) resolve nested/inherited base types and chained
  spellings.  Each class body gets its own deferred-method buffer
  (`W_DEFER_BASEP`/`W_DEFER_STK`, `NCC_DEFER`/`NCC_DEFER1..`, `NCC_DEFSAVE`)
  so inline nested methods, constructors, destructors, `operator=` and
  conversion operators defer and replay at their own class completion,
  seeing members/methods declared later; nested down-arena member tables
  publish incrementally while open and `mem_rev` handles zero-member nested
  classes.  Recent class/nested/defer scratch words were consolidated into
  the `0xF0000..0xF0FFF` kdata window (`0xF0920..0xF0930`) because direct
  `#W_*` references above `0xF0FFF` assemble as low-address base-r0 accesses.
  Positive coverage includes nested definitions/forward declarations, outer
  private aliases used from nested classes, later-declared members and
  cross-method calls, inline nested ctors/dtors/operator=/conversion, nested
  base classes with explicit base mem-initializers, nested member objects,
  chained qualified types/expressions/static calls, out-of-line nested
  methods/static data, shadowing, two outer classes with same nested name,
  derived outer unqualified lookup, `sizeof`/parameters, clang++/g++ parity
  and native x86-64.  Negatives cover `!C0058` private/protected nested types
  outside/derived/unrelated/as-base/private-inherited, `!C005B` ambiguous
  inherited nested types, `!C0048` missing nested type/out-of-line nested
  class/static member, `!C001E`/`!C0006` leaked unqualified nested type names
  and `!C0017` nested tag conflicting with a non-class alias.  Limits:
  using-declarations/directives/namespaces, alias templates and class nesting
  beyond eight active defer frames remain unsupported; out-of-line nested
  constructor/destructor/conversion-operator definitions, class-scoped enums,
  local block-scope types and qualified elaborated-type-specifiers landed in
  later slices.

- **Out-of-line nested constructors, destructors and conversion operators**
  (`tools/ncc_cpp_nestool_gate.sh`): `class_tag_match_rhs` now takes
  `(r1=class type, r2=token word address)` and matches both global/lexical
  `SK_TYPE` tag symbols and nested-class `SK_MEMBER` aliases marked
  `SY_USED_CLSTAG` whose `SY_TYPE` equals the class type; `tokptr_is_str`
  compares an arbitrary token pointer's spelling with a string.  After
  resolving a qualified class-scoped type segment and seeing another `::`,
  `pts_qual_alias_try` peeks the following token (`p_peek`) and stops at the
  qualified class-type prefix when the remaining suffix starts an out-of-line
  nested destructor (`~`), conversion operator (`operator`) or constructor
  (identifier matching the current class tag), leaving `::` for
  `p_ctor_outofline`.  `p_ctor_outofline` constructor/destructor tag checks
  use `class_tag_match_rhs` on `W_DECLBASE` instead of lexical/global
  `SK_TYPE` lookup, so nested and top-level out-of-line constructors,
  destructors, conversion operators and nested base constructor
  initializers resolve the correct class type.  Positive coverage includes
  two-level and three-level out-of-line nested constructors (overloads,
  mem-initializer lists and bodies), destructors with side effects,
  conversion operators (const and non-const), out-of-line nested
  `operator=`, nested base/derived constructor initializers, out-of-line
  top-level special members, clang++/g++ parity and native x86-64.  Negatives
  cover `!C0058` private nested constructor call, `!C0048` missing outer/
  intermediate/final nested tags for out-of-line constructors/destructors,
  `!C0017` wrong nested destructor tag name, `!C001E` unqualified nested
  constructor definition and `!C0029` constructor argument-count mismatch.
  Limits: out-of-line definitions whose qualified class prefix itself names a
  private/protected nested type remain access-checked from namespace context;
  using-declarations/directives/namespaces, alias templates and class nesting
  beyond eight active defer frames remain unsupported; class-scoped enums,
  local block-scope types and qualified elaborated-type-specifiers landed in
  later slices.

- **Class-scoped unscoped enumerations** (`tools/ncc_cpp_clsenum_gate.sh`):
  `p_enum_spec` detects direct class member context (`W_CLS_MEMB` and
  `W_STRUCTID`), registers an enum tag as a class-scoped `SK_MEMBER` type
  alias (`SY_USED_CTYPE`, owner `SY_NP`, access `SY_CLS`, `T_INT` type and
  size 4, reusing an existing direct class alias) and creates fresh
  class-owned `SK_ENUM` enumerator symbols (`SY_NP` owner, `SY_CLS` access,
  `SY_AUX` value, `T_INT` type and size 4); anonymous enums register
  enumerators only, and `pss_mem_go` skips the member semicolon when
  `W_STRUCT_DECL` marks a type-only enum declaration.  `sym_find_tok`
  excludes class-owned `SK_ENUM` symbols (`SY_NP != 0`) from lexical/global
  enum lookup so constants do not leak.  `cenum_find_direct`,
  `cenum_search_rec`, `class_enum_lookup` and `class_enum_lookup_chain`
  mirror the class type alias lookup over the base graph (direct hides base,
  ambiguity `!C005B`, effective access/friend/nested/derived checks through
  `ctype_access_check`) and walk enclosing classes via `TY_COUNT`.
  `pp_ident_var` in class context resolves locals first, then class/enclosing
  enum constants before namespace/global enums/class members, and
  `pp_qualified` resolves `Class[::Nested]::Enumerator` before static
  method/data lookup and emits an immediate int rvalue.  `p_cunary` resolves
  unqualified class enum constants in integral constant expressions and
  `p_cenum_qualified_const` parses qualified `Class[::Nested]::Enumerator`
  chains for array bounds, switch cases and global array bounds.  Positive
  coverage includes named/anonymous class enums, enum tags as member/
  parameter/return types, dependent enumerator values, member array bounds,
  `static_assert`, derived/protected/private/friend access, three-level
  nested qualification, qualified switch cases, global arrays bounded by
  class enum constants, class member default initializers, class constants
  shadowing global enum constants, global enum regression, clang++/g++
  parity and native x86-64.  Negatives cover `!C0058` private/protected class
  enum constants/types outside/derived/private-inherited, `!C005B` ambiguous
  inherited class enum constants/types, `!C0048` missing class enum
  constants/types, `!C0006` leaked unqualified class enum constant and
  `!C0016` assignment to an enumerator.  Limits: distinct enum type identity
  (enum types remain modeled as `int`) and unqualified class enum names in
  out-of-line static data member initializers (use `Class::Name`) remain
  unsupported; local enum definitions in function blocks landed in the next
  local-type slice, scoped enums and enum-name qualification landed in the
  enum-name slice, and fixed enum underlying types landed in the next
  enum-underlying slice.

- **Block-scope local classes, unions and enums**
  (`tools/ncc_cpp_localtype_gate.sh`): `p_decl` accepts type-only block
  declarations after `p_typespec` (`struct`/`class`/`union`/`enum` definition
  or forward declaration followed by `;`).  Block-scope class/union tags are
  resolved only in the exact current scope by `sym_find_type_local_exact`,
  reuse a same-block forward declaration, otherwise create a fresh local
  `SK_TYPE` tag that shadows outer/global tags; file-scope tag handling is
  unchanged.  Block-scope enum tags register an exact-scope `SK_TYPE` alias
  (`T_INT`, size 4), while local enumerators are created as fresh scoped
  `SK_ENUM` symbols (`sym_new_cur`) so inner blocks shadow outer/global
  enumerators without overwriting their values; `sym_find_tok` now
  scope-checks `SK_ENUM` lexical lookup and file-scope enum enumerators keep
  their existing symbol reuse.  Local class method replay preserves the
  enclosing function emission context (`W_FUNCSYM`, `W_LASTFUNC`,
  `W_FUNCRET`, `W_FUNCARG`, `W_FUNCNP`, `W_METHODTYPE`, `W_NO_THIS`,
  `W_DEFKIND`, `W_CTORDEF`, `W_FSKIP`, `W_FENTRY`, `W_TG_N`, `W_THIS_SYM`,
  declaration/member flags and `W_ALIGNAS`) across `defer_replay`, and
  isolates parser/control state per active replay depth: replay snapshots
  and saved parser globals use per-depth buffers, extra scalar saves cover
  `W_BRK_N`/`W_CNT_N`/`W_CASE_N`/`W_CASEBASE`/`W_DEFTGT`/`W_DEFSET` and
  switch scratch state, and active prefixes of `W_SCOPEPAR`, `W_LOOPS`,
  `W_BRK_TAB`, `W_CNT_TAB`, `NCC_GOTOB` and `NCC_CASEB` are saved/restored
  in depth frames (`NCC_RSAVE`/`NCC_RSVSTRIDE`), so method loops/switches/
  gotos cannot corrupt outer break/continue targets, switch dispatch or
  pending gotos, and local classes inside replayed methods nest reentrantly.
  Replayed methods allocate fresh high scope ids from `W_SCOPEHI` with the
  function scope parent linked to the class's enclosing block
  (`W_RSV_ENSCOPE`), so enclosing-block types/enums/typedefs/static locals
  resolve at any block nesting depth while method-local typedefs/enums stay
  out of outer and sibling-method scopes; `sym_find_tok`/`sym_find_tok_cv`
  additionally allow `SK_LOCAL` static locals (`SY_CLS=1`) owned by the
  immediate enclosing function (`W_RSV_ENFUNC`) while still rejecting
  automatic locals/parameters.  Injected class-name fallback in
  `p_typespec`/`p_is_type` lets local class methods name their own class in
  parameters, return types and bodies.  Positive coverage includes local
  struct/class/union/enum definitions, methods, ctors/dtors, copy
  construction, `operator=`, conversion operators, static/nested classes,
  nested typedef/`using`/enums, local inheritance, local class arrays,
  injected class-name parameters, method-local type/enum isolation,
  enclosing enum/typedef/static-local lookup, enum shadowing/scoping/casts/
  switches/array bounds, outer loop/switch/goto preservation across method
  control flow, nested local class replay, same local names in two
  functions, clang++/g++ parity and native x86-64.  Negatives cover
  `!C0006` leaked local class/enum tags and enum constants, `!C0006`
  automatic local/parameter capture, `!C0058` private data/method/ctor
  access, `!C0048` missing local method and `!C0006` method-local typedef/
  enum leakage to outer or sibling scopes.  Limits: local enum forward
  declarations without a body and local-class static-data-member
  prohibitions are not diagnosed yet; using-declarations/directives/
  namespaces, alias templates and class nesting beyond eight active defer
  frames remain unsupported; qualified elaborated-type-specifiers landed in
  the next slice, scoped enums/enum-name qualification in the enum-name
  slice, and fixed enum underlying types in the enum-underlying slice.  New
  scratch `W_RSV_ENSCOPE`/`W_RSV_ENFUNC`/`W_SCOPEHI` live in the kdata window
  at `0xF0933`..`0xF0935`.

- **Qualified elaborated-type-specifiers and out-of-line nested definitions**
  (`tools/ncc_cpp_elabtype_gate.sh`): `p_struct_spec` recognizes
  `struct`/`class`/`union` followed by a qualified name
  `Outer[::...]::Inner`, resolves the chain through `pts_qual_alias_try`
  (inherited lookup, ambiguity `!C005B`, access `!C0058`, missing `!C0048`)
  and validates that the final alias carries `SY_USED_CLSTAG` and a
  class/union type kind matching the class-key (otherwise `!C0017`).  A plain
  elaborated reference returns the existing type id without marking
  `W_STRUCT_DECL` and restores the caller's `W_STRUCTID`/`W_CLS_MEMB`.  A
  following `:` or `{` is treated as an out-of-line nested class/union
  definition: `qual_name_def_ahead` performs a non-consuming scan using its
  own `NCC_QC_SAVE` snapshot, `W_CT_NOACC` suppresses class type access checks
  during header resolution so private/protected nested types can be defined
  out of line (while ordinary references keep the access check), and the
  resolved type id, nested alias symbol and owning class (`SY_NP` ->
  `W_CLS_PARENT`) enter the normal base/member/defer parse so the
  forward-declared nested type is completed in place (tag alias size/type
  updated by `pss_final`).  `p_enum_spec` recognizes `enum Outer::E`,
  resolves the qualified class alias and requires the new `SY_USED_CENUM`
  marker (`0x00200000`, set alongside `SY_USED_CTYPE` when a class-scoped
  enum tag is registered); non-enum aliases or class tags are rejected with
  `!C0017` and the elaborated expression yields `T_INT`.  `pss_friend_decl`
  also accepts qualified `friend class/struct/union Outer::X;` declarations,
  validating the qualified class tag and registering the final name for
  friend lookup.  `ctype_access_check` honors `W_CT_NOACC` only during
  out-of-line definition header lookup; new scratch `W_CT_NOACC` lives in the
  kdata window at `0xF0936`.  Positive coverage includes qualified struct/
  class/union/enum elaborated uses in variables, pointers, parameters,
  returns, casts, `sizeof`, `new`/`delete`, arrays, typedefs and const
  references; local qualified nested types; private outer nested types named
  in nested-class member declarations; inherited nested/enum qualification;
  public/private/`class`-key/union/base-clause/two-level/out-of-line nested
  definitions; forward pointers before definition; out-of-line methods;
  nested deferred inline methods and loops; qualified friend declaration
  parsing; clang++/g++ parity and native x86-64.  Negatives cover `!C0048`
  missing outer/final/enum qualifiers, `!C0058` private nested class/enum and
  private intermediate qualifiers, `!C005B` ambiguous inherited nested types,
  `!C0017` class-key/union/enum/typedef kind mismatches and `!C0017`
  out-of-line definition kind mismatch.  Limits: qualified elaborated
  specifiers must name an actual class/union/enum tag (typedef aliases are
  rejected); friend access through nested-class name records keeps the
  existing friend lookup behavior; scoped enums and enum-name qualification
  landed in the next enum-name slice, fixed enum underlying types in the
  enum-underlying slice, and out-of-line nested enum definitions in the
  out-of-line enum slice.

- **Scoped enumerations and enum-name qualification**
  (`tools/ncc_cpp_enumqual_gate.sh`): `p_enum_spec` parses `enum class` /
  `enum struct` (`W_ENUM_SCOPED`, requiring a tag identifier) and registers
  enum tags with `SY_USED_CENUM` (`0x00200000`) plus `SY_USED_ESCP`
  (`0x00100000`) for scoped enums.  Class-scoped enum tags remain
  `SK_MEMBER` aliases (`CTYPE|CENUM|ESCP`, owner/access); block and file enum
  tags now use exact-scope `SK_TYPE` aliases (global named enum tags are
  registered instead of left untracked).  When no exact-scope tag exists, a
  following `{` creates a new tag while a no-body elaborated `enum E`
  reference resolves an enclosing/global enum tag, so `enum E e` does not
  shadow an outer enum with an empty local tag.  Each enumerator records its
  enum tag backlink (`tag symbol index + 1`) in `SY_OFF` and the scoped
  marker in `SY_USED`; scoped, class-owned and block-local enumerators are
  fresh symbols while file-scope unscoped enumerators keep `sym_get_cur`
  reuse.  `sym_find_tok` and `cenum_find_direct` skip scoped enumerators so
  they never appear unqualified or through `Class::Name`.  The new
  `enum_member_lookup` resolves a member name against one enum tag via the
  `SY_OFF` backlink.  `p_cenum_qualified_const` now parses both
  `Class[::Nested]::Enumerator` and `Enum::Enumerator` chains (including
  intermediate enum tag qualifiers) for constant expressions, while
  `pp_qualified`/`ppq_enum_member` emit immediate values for runtime
  `Enum::Member` expressions and preserve class static/enum/functional-cast
  paths.  `p_cunary` falls back to the current enum tag `W_ENUM_TAG` so
  earlier enumerators of a scoped enum remain visible unqualified in later
  enumerator initializers (`enum class E { A = 1, B = A + 2 }`), and
  `W_ENUM_TAG`/`W_ENUM_SCOPED` are cleared when `p_enum_spec` finishes so
  scoped enumerators do not leak.  Positive coverage includes unscoped
  global/local/class enum-name qualification, `enum class`/`enum struct`,
  forward scoped enum declaration/definition, dependent enumerators,
  duplicate enumerator names across enums, public/private/inherited/nested/
  three-level class enum qualifications, runtime and constant expressions,
  array bounds, switch cases, `static_cast`, global enum variables,
  clang++/g++ parity and native x86-64.  Negatives cover `!C0006`
  unqualified scoped enumerator leaks, `!C0048` missing/wrong enum members
  and scoped class constants through `Class::Name`, `!C0058` private/
  protected scoped enums, `!C001F` missing/wrong members in constant
  expressions, `!C0017` anonymous scoped enums and `!C005B` ambiguous
  inherited scoped enums.  Limits: distinct enum type identity and implicit
  conversion checks remain modeled as `int` (scoped enum values still carry
  `T_INT`); fixed enum underlying types and `: type` declarations landed in
  the next enum-underlying slice, out-of-line nested enum definitions in the
  out-of-line enum slice, and enum-name qualification through typedef/using
  aliases in the enum-alias slice.  New scratch `W_ENUM_TAG`/`W_ENUM_SCOPED`
  live in the kdata window at `0xF0937`/`0xF0938` and tag marker
  `SY_USED_ESCP` is `0x00100000`.

- **Fixed enum underlying types and `: type` declarations**
  (`tools/ncc_cpp_enumunder_gate.sh`): `p_enum_spec` parses an optional
  `: type` after an enum tag (or on an anonymous enum) through `p_typespec`,
  accepts only integral kinds (`TY_INT`, `TY_LL`, `TY_BOOL`; other kinds
  report `!C0017`), stores the underlying type id and size on the enum tag
  (`SY_TYPE`/`SY_SIZE`) and returns it through `W_ENUM_RET`.  New enum tags
  default to `T_INT`; existing enum tags preserve their underlying type on
  elaborated `enum E` references, while declarations/definitions/forwards
  (explicit `: type` or implicit default int) must match the existing tag's
  underlying type or report `!C0017`.  Exact-scope/global tag lookup and
  outer-scope tag lookup both load the tag underlying type into `W_ENUM_RET`;
  qualified elaborated `enum Outer::E` loads the class tag's underlying
  type.  Enum variables, arrays, class members, local enums, anonymous
  fixed-underlying enums and `sizeof` therefore use the specified integral
  width/signedness while enumerator values stay modeled as `int`.  Positive
  coverage includes scoped/unscoped `unsigned char`/`short`/`signed char`/
  `unsigned short`/`int`/`unsigned int`/`long long`/`bool` underlying types,
  negative and large values, scoped/unscoped fixed-underlying forward
  declarations and definitions, anonymous fixed-underlying enums, class/local
  enums and member layout, qualified elaborated references, typedef-named
  underlying types, dependent enum initializers, global variables/arrays,
  clang++/g++ parity and native x86-64.  Negatives cover `!C0017`
  float/double/pointer/struct/void underlying types and mismatched scoped/
  unscoped forward, redefinition, local and class-member enum redeclarations
  with explicit or implicit default underlying type.  Limits: distinct enum
  type identity and implicit conversion rules remain modeled via the
  underlying integer type/enumerator `int` values (no separate enum type
  checker), enumerator value range diagnostics are not enforced;
  out-of-line nested enum definitions landed in the next slice and enum-name
  qualification through typedef/using aliases in the enum-alias slice.  New
  scratch `W_ENUM_RET`/`W_ENUM_UNDER`/`W_ENUM_OLD`/`W_ENUM_HASUNDER` live in
  the kdata window at `0xF0939`..`0xF093C`.

- **Out-of-line nested enum definitions**
  (`tools/ncc_cpp_outenum_gate.sh`): `p_enum_spec` routes the scoped
  `enum class`/`enum struct` path through `pes_chk_qualified`, which resolves
  a qualified enum name with `pts_qual_alias_try` and distinguishes a type
  reference from an out-of-line definition when followed by `:`/`{` (or
  scoped syntax).  `qual_name_def_ahead` and `W_CT_NOACC` suppress namespace
  access checks only during definition header resolution so private nested
  enums can be defined out of line while ordinary references still report
  `!C0058`.  The final alias must carry `SY_USED_CENUM` and its
  `SY_USED_ESCP` scoped flag must match the `enum` versus `enum class/struct`
  form (`!C0017` otherwise); unscoped qualified references return the tag's
  underlying type.  Definitions adopt the tag owner (`SY_NP`) into the
  `p_enum_spec` owner slot, the tag access (`SY_CLS`) into `W_ACCESS` (saved
  and restored through `W_ENUM_SAVEACC`), the tag `SY_TYPE` into
  `W_ENUM_RET`, the tag symbol index+1 into `W_ENUM_TAG` and set
  `W_ENUM_OLD=1`, then re-enter the normal `: type`/enumerator body path.
  Underlying-type matching, enumerator owner/access metadata, tag backlinks
  and scoped markers are therefore shared with in-class enum definitions;
  default-int forward declarations, two-level class prefixes, private/friend
  access and class-owned constant lookup work for out-of-line definitions.
  Positive coverage includes unscoped/scoped/enum-struct, private, friend,
  two-level, default-int-forward and dependent-initializer out-of-line nested
  enum definitions, class-owned unscoped and scoped constant lookup,
  underlying widths/sizes, global arrays, clang++/g++ parity and native
  x86-64.  Negatives cover `!C0048` missing/inaccessible/wrong-level tags,
  `!C0017` scopedness and underlying-type mismatches, omitted repeated
  underlying types, invalid out-of-line underlying types, and `!C0058`
  private enum types/constants accessed outside.  Limits: distinct enum
  type identity/implicit conversions remain modeled via the underlying
  integer type and `int` enumerator values and enumerator range checks remain
  unenforced; enum-name qualification through typedef/using aliases landed in
  the next enum-alias slice.  New scratch `W_ENUM_SAVEACC` lives in the
  kdata window at `0xF093D`.

- **Enum-name qualification through typedef/using aliases**
  (`tools/ncc_cpp_enumalias_gate.sh`): `p_typespec` resets `W_ALIAS_ETAG` and
  records resolved enum tag/alias symbols via `etag_record_sym` (both
  unqualified found symbols and qualified `pts_qual_alias_try` results);
  `p_enum_spec` publishes its resolved enum tag symbol into `W_ALIAS_ETAG` at
  `pes_done`, including qualified enum references.  `alias_mark_enum` is
  called after `p_using_alias_parse`, `pss_typedef_one`, `pd_typedef` and
  `pde_typedef`: when the new alias `SY_TYPE` equals the recorded enum
  source's `SY_TYPE` (simple enum type, including const-qualified aliases;
  pointer/array/function/reference types differ), it stores the source tag
  index+1 in the alias `SY_OFF` and ORs `SY_USED_CENUM` (`0x00200000`) into
  the alias `SY_USED`.  `p_array_suffix` and `p_func_type_from_params` save
  and restore `W_ALIAS_ETAG` (via the `W_ALIAS_FSAVE` scratch and stack) so
  nested declarator parsing and comma typedef declarations preserve the base
  enum origin.  `enum_tag_resolve` follows `SY_OFF` alias chains to the
  actual tag, and `enum_member_lookup` uses it so `pp_qualified` and
  `p_cenum_qualified_const` resolve `Alias::Member` and
  `Class::Alias::Member` in runtime and constant expressions for unscoped and
  scoped enums, typedef/using aliases, alias chains, class/local/global
  aliases and const aliases.  Positive coverage includes all those alias
  forms, mixed comma typedefs with pointer aliases, alias chains, underlying
  sizes, array bounds, switch cases, alias variables/parameters, alias to an
  out-of-line nested enum definition, clang++/g++ parity and native x86-64.
  Negatives cover `!C0048`/`!C001F` missing and wrong-enum alias members in
  expression/constant contexts, pointer/array/function aliases used as enum
  qualifiers, `!C0006` unqualified scoped enumerator leaks through aliases,
  const-alias missing members and class-scoped alias wrong/missing/leaked
  member cases.  Limits: distinct enum type identity/implicit conversions
  remain modeled via the underlying integer type and `int` enumerators,
  enumerator range checks are not enforced, and enum-name qualification
  requires a simple enum type alias (pointer/reference/array/function aliases
  are not enum qualifiers); new scratch `W_ALIAS_ETAG`/`W_ALIAS_FSAVE` live
  in the kdata window at `0xF093E`/`0xF093F`.

- **Qualified non-pointer function types and ref-qualified member pointers**
  (`tools/ncc_cpp_fntypequal_gate.sh`): `p_func_type_from_params` parses
  trailing `const` / `&` or `&&` / `noexcept` function-type qualifiers in
  grammar order through `W_FT_CONST`/`W_FT_NOEXC`/`W_FT_RQ`, applying existing
  `ty_func_set_const`/`ty_func_set_noexcept` and new `ty_func_set_rq`
  (`TY_FUNC` `TY_SIGN` bits 8 and 16 mark lvalue/rvalue ref-qualification;
  `ty_func_rq` decodes them).  `ty_func_same` compares ref-qualifiers;
  `ty_func_from_method` propagates a method's `SY_RQ` onto its function type
  and `method_sig_match` requires the expected function type's ref-qualifier
  to match, so `&`/`&&`/const/noexcept overloads resolve by expected target
  type.  `p_funcptr_decl` and `p_funcptr_type` parse optional trailing
  member-function-pointer ref-qualifiers (`W_FP_RQ`/`W_FPT_RQ`) for locals,
  globals, parameters, returns and cast type-ids.  `p_ptr_suffix`'s
  `T C::*name` path now builds `TY_MFUNC` when `T` is a function type
  (including non-pointer function typedef/using aliases) instead of a data
  `TY_MEMPTR`, and uses new `W_PTR_BASE` scratch so symbol-table name lookup
  cannot clobber the base type; function-type aliases therefore compose with
  member-pointer declarations (`R C::*p`, including class-scoped aliases).
  `check_func_refq_wrap` rejects pointer/reference wrapping of `TY_FUNC`
  carrying const or a ref-qualifier (abominable function types, `!C0017`).
  `ptr_const_check` requires exact member-pointer ref-qualifier matching
  while retaining directional noexcept removal, and `mfunc_receiver_check`
  (receiver rvalue flag saved in `W_MP_OBJRVAL`, arrow receivers always
  lvalue) rejects calling `&&` member pointers on lvalues or `&` member
  pointers on rvalues with `!C005E`.  Positive coverage includes noexcept
  function typedef/using pointers, noexcept removal and overload selection,
  variadic noexcept aliases, direct and alias member-function pointers with
  const/&/&&/noexcept qualifiers, expected-type overload selection,
  lvalue/xvalue receiver calls, const receivers, member-pointer parameters/
  returns, class-scoped aliases, same-qualifier and noexcept-removal
  `static_cast` type-ids, clang++/g++ parity and native x86-64.  Negatives
  cover `!C0017` pointer/reference to const-/ref-qualified function aliases,
  `!C0048` adding noexcept through alias pointers in init/`static_cast` and
  mismatched member-pointer init, `!C000B` mismatched member-pointer
  const/ref/noexcept assignments and `static_cast`, and `!C005E` lvalue/rvalue
  receiver mismatches through direct and alias member pointers (`.*`/`->*`).
  Limits: volatile-qualified function types, parameterized
  `noexcept(expr)`/`noexcept(false)`, function-type parameter decay by value
  and class-value ref-qualified function types remain unsupported; new
  scratch `W_FP_RQ`..`W_MP_OBJRVAL` live in the kdata window at
  `0xF0940`..`0xF0946`.

- **Class-scope using-declarations** (`tools/ncc_cpp_usingdecl_gate.sh`):
  class member parsing recognizes `using Base::member;` (including qualified
  base paths such as `Outer::Base::member` and typedef/alias base names) and
  requires the named class to be a distinct base of the current class
  (`!C0048` otherwise).  `pss_using_decl` resolves the named base in the
  derived class context (`W_CURTHIS` temporarily the current class), probes
  nested types/typedefs/using aliases/enum tags through `class_type_lookup`,
  class-owned unscoped enumerators through `class_enum_lookup`, data/static
  members through `member_search` and member functions through `mt_search`,
  applying accessibility checks in the derived context and the using-
  declaration's access label.  Selected nested types and aliases are copied
  into fresh class-owned `SK_MEMBER` symbols (type/size/flags preserved;
  enum tags chain their `SY_OFF` backlink to the target symbol so
  `Derived::Enum::Member` resolves the original enumerators); selected
  unscoped enumerators are copied as class-owned `SK_ENUM` constants with
  the same value.  Data/static member selections create new `SK_USING`
  symbols (kind 9, `SY_NP`=owner derived class, `SY_CLS`=using access) storing
  the target type, member flags (static/bitfield/const) and absolute offset
  (adding the derived-to-base subobject offset for non-static fields plus the
  target const bit); `using_member_in_class` is consulted by `member_search`
  with the using access level, and direct or using-declared members now hide
  base-class members of the same name.  Method selections store the target
  declaring class; `mt_search` redirects the mangled overload-lookup token to
  the target class, applies using access, records `W_MT_SCAN` for the receiver
  this-adjustment, and lets `sym_method_lookup_typed` choose among the target
  overload set (including const/ref-qualified overloads and virtual dispatch
  through the original method symbol); `mf_find_addr` redirects
  `&Class::member` address lookups to the target method with using access.
  New `access_check_level` centralizes effective-access checks with
  `CV_PROBE`/`CTL_PROBE` probe bypasses.  Class field, static-field and
  function-pointer member symbols are now allocated freshly with
  `sym_new_cur`, so same-named members in different classes keep independent
  access/const/type metadata.  Positive coverage includes protected/public
  access re-export, private-inheritance re-export, private/protected using
  sections, qualified/nested base paths, typedef base aliases, multiple-base
  field and method disambiguation with non-primary offsets, inherited using
  chains, static fields/methods, overloaded/const/ref-qualified/virtual
  methods, member-pointer address through using, nested classes/typedefs/
  using aliases/enum tags/enumerators, constant expressions, clang++/g++
  parity and native x86-64.  Negatives cover `!C0058` private target
  members/types/enumerators and private/protected using-section or member-
  pointer access failures, `!C0048` missing/non-base/self targets, wrong
  enum members and const-receiver method calls, `!C005B` ambiguous target
  base members, and `!C000B` const field mutation through using.  Limits:
  using-declarations of constructors/destructors/operators, namespace and
  block-scope using-declarations/directives, alias templates, and combining a
  using-declaration with same-name overloads declared directly in the derived
  class remain unsupported; duplicate using records for one name in a class
  resolved only the newest record at that slice (now covered by
  `ncc_cpp_usingdup_gate` below).  New scratch `W_MS_SYM` and
  `W_USE_OWNER`..`W_MFT_UCLS` live in the kdata window at
  `0xF0947`..`0xF094F`.

- **Constant-expression noexcept specifications**
  (`tools/ncc_cpp_noexceptspec_gate.sh`): `p_noexcept_spec` consumes a trailing
  `noexcept` token and either leaves the plain noexcept flag true or parses
  `noexcept ( constant-expression )` using the `p_cexpr` evaluator (extended
  by the next item to the full integer operator ladder).
  `p_cexpr` supports integer/char literals, enum constants (including
  `true`/`false` and qualified/class enumerators), unary operators and the
  supported C/C++ integer operator set; a nonzero result
  enables the noexcept flag and zero clears it, so `noexcept(false)`/`noexcept(0)`
  denote potentially-throwing functions while `noexcept(true)`/`noexcept(1)`
  are equivalent to plain `noexcept`.  The helper is used by
  `pfu_spec_noexc` (free functions, methods, constructors, destructors and
  conversion operators), `p_funcptr_decl`/`p_funcptr_type` (pointer and
  member-function-pointer declarators and cast type-ids) and
  `p_func_type_from_params` (typedef/using non-pointer function type aliases,
  including const/ref-qualified aliases).  `defer_skip_ctor` skips an optional
  constructor `noexcept` or balanced `noexcept(...)` specification before the
  mem-initializer `:`, body `{` or `;` so inline constructors with
  parameterized noexcept defer and replay.  Existing noexcept conversion and
  overload-selection rules are unchanged: evaluated-true types behave like
  noexcept and evaluated-false types like unqualified potentially-throwing
  types for pointer/member-pointer init, assignment, casts, overloads and
  function-type aliases.  Positive coverage includes `noexcept(true)`,
  `noexcept(false)`, integer expressions, `true`/`false`, free functions and
  function pointers, typedef/using/parameter/cast type-ids, overload
  selection, local member pointers, ref-qualified function aliases, inline
  and out-of-line constructors/destructors/methods/conversion operators,
  clang++/g++ parity and native x86-64.  Negatives cover `!C001F`
  empty/nonconstant expressions in functions, typedefs, constructors and
  destructors, `!C000A` missing `)`, `!C0048` adding noexcept(true) in pointer
  init/`static_cast`/call argument and expression-evaluated true/false
  mismatches, and `!C000B` member-function-pointer noexcept target mismatches
  including evaluated `noexcept(false)`.  Limits at that slice: `noexcept(...)`
  specifications accepted only the `p_cexpr` constant-expression subset
  (assignment/comma/casts/`sizeof`/call/member-access/type-trait/floating
  expressions remain unsupported; relational/logical/conditional and the rest
  of the integer operator ladder are covered by the `ncc_cpp_cexpr_gate`
  entry below), the `noexcept` expression operator was not yet supported
  (covered by the `ncc_cpp_noexceptop_gate` entry above), and trailing
  noexcept specifications on struct member-function-pointer field
  declarations were not yet parsed (covered by the mfpfield slice above).

- **Full integer operators in constant-expression evaluator `p_cexpr`**
  (`tools/ncc_cpp_cexpr_gate.sh`): `p_cexpr` (used by array bounds, enum
  initializers, bitfield widths, `alignas`, `noexcept` specifications,
  designated-index bounds and switch `case` labels) now parses the standard
  C/C++ integer operator precedence ladder: unary `+ - ! ~`, multiplicative
  `* / %`, additive `+ -`, shifts `<< >>`, relational `< <= > >=`, equality
  `== !=`, bitwise `&`, `^`, `|`, logical `&&`, `||`, and right-associative
  conditional `?:`.  Unary `!` and comparisons produce 0/1; bitwise ops use
  the 32-lane `BOOL.8`/`BOOL.6`/`BOOL.14` and `BOOL.3` complement; shifts use
  the existing `ni_shl`/`ni_sar` helpers (arithmetic right shift) with
  explicit `0..31` count validation; values remain signed 32-bit words with
  existing 32-bit wrap semantics.  Logical `&&`/`||` and `?:` short-circuit by
  raising the new kdata scratch counter `W_CEXPR_SKIP` while parsing
  unevaluated operands: division/modulo by zero and shift-count diagnostics
  are suppressed there, simple nonconstant identifiers parse as skipped
  values, both conditional arms are still syntax/balance checked, and
  evaluated division/modulo by zero or out-of-range shifts report `!C001F`.
  Existing literal/char, global/enum, qualified/class enum, unary sign,
  division/remainder and `noexcept(false)`/`noexcept(2-1)` behavior is
  preserved.  Positive coverage includes global/local array bounds, enums,
  scoped and qualified class enum constants, bitfields, `alignas`,
  `static_assert`, `noexcept` specs, switch case labels, precedence and
  associativity edges, short-circuit zero-division and skipped-variable
  operands, host clang++/g++ parity and native x86-64.  Twelve negatives cover
  `!C001F` division/modulo by zero, negative/overshift counts, nonconstant
  array/enum operands, non-skipped variable logical RHS, malformed `&&&`,
  missing ternary arm and missing `~` operand, `!C000C` missing `:`, and
  `!C000A` missing `)`, with host clang++/g++ rejection of every negative.
  Limits: no assignment, comma, casts, `sizeof`, function calls, member
  access, type traits or floating-point constants; no full C integer
  promotion/unsigned-type tracking beyond signed 32-bit word values; skipped
  operands only accept simple nonconstant identifiers, not arbitrary
  unsupported syntax; the preprocessor `#if` evaluator `ppexpr` is separate.
  New kdata scratch `W_CEXPR_SKIP` lives at `0xF0968` and is zeroed at
  `ncc_compile` start.

- **Function parameter type adjustment by value**
  (`tools/ncc_cpp_paramdecay_gate.sh`): `ty_param_adj`/`p_param_suffix`
  implement C++ [dcl.fct] parameter adjustment for by-value parameters:
  arrays adjust to pointers to their element type (outermost dimension
  dropped, multi-dimensional arrays become pointer-to-inner-array, and
  `const` element arrays become pointer-to-const), function types adjust to
  pointers to function, and other types pass through unchanged.  Direct
  function declarator parameter suffixes such as `int g(int)` parse through
  `p_func_type_from_params`; abominable const/ref-qualified function types
  are rejected via `check_func_refq_wrap` (`!C0017`).  All parameter-list
  parsers apply the adjustment: `pfu` free/member/constructor parameter
  lists (named and unnamed), `p_funcptr_param_list` for function/member-
  function-pointer declarators, typedef/using function type aliases, cast
  type-ids and nested function-pointer parameters, and `pssfp` struct
  function-pointer field parameter lists.  `ty_array` now canonicalizes
  structurally identical array types by base/count so decayed pointer-to-
  array parameter types in multi-dimensional declarations compare
  consistently; `link_proto_entry` and `method_sig_match` accept
  structurally equal function-pointer parameter chains through
  `ty_fp_chain_cmp`, so prototypes/definitions and member-pointer address
  selection with function-type parameters link/select correctly.  `pssfp`
  also passes `ty_func_set_params` the function type/param-start/count and
  keeps appended `W_PARAMP` entries across fields, so multiple function-
  pointer fields in one struct retain their parameter types.  Positive
  coverage includes array parameters (named/unnamed/const/multi-dimensional),
  typedef-array parameters, function-type and direct-function parameters
  (including noexcept/variadic aliases), function/member-function pointers,
  function-type aliases (`typedef`/`using`) and direct function typedefs,
  constructors, struct function-pointer fields, prototypes/definitions,
  `static_cast` and alias conversions, clang++/g++ parity and native
  x86-64.  Negatives cover `!C0048` array/function/const/inner-dimension
  function-pointer initialization, struct field and member-pointer mismatches
  and `!C0017` abominable const/ref-qualified function parameter types.
  Limits at that slice: pointer-to-array parameter declarators
  (`int (*a)[3]`), array-of-function-pointer parameter declarators,
  `static`/cv-qualified array bounds, and member-function-pointer struct
  fields were not yet supported (pointer-to-array and array-of-function-
  pointer parameters are covered by the next slice; member-function-pointer
  fields by the mfpfield slice below).  No new kdata scratch words were
  added; the obsolete `W_PARM_SAVE` word was removed.

- **Struct member-function-pointer and qualified/noexcept function-pointer
  fields** (`tools/ncc_cpp_mfpfield_gate.sh`): `pssfp` now accepts both
  `Ret (*name)(params)` and `Ret (Class::*name)(params)` field declarators
  (using `p_memptr_pending`, class type lookup and `ty_mfunc` instead of
  `ty_ptr`), and parses trailing member `const`, `&`/`&&` and
  `noexcept`/`noexcept(constant-expression)` qualifiers (the latter through
  `p_noexcept_spec`), applying them with `ty_func_set_const`/`rq`/`noexcept`
  before wrapping the field type.  Plain function-pointer fields parse
  trailing noexcept specs while invalid const/ref qualifiers remain
  rejected; field parameter lists continue through `p_param_suffix`/the
  appended `W_PARAMP` arena so array/function decay, aliases, variadic
  markers and multiple fields remain intact.  Positive coverage includes
  plain noexcept fields (true/false/expression), member-pointer fields with
  const/`&`/`&&`/noexcept/noexcept(false)/noexcept(expression), methods with
  array/function-alias/regular/multi-arg/variadic parameters, field loads
  into local member pointers, calls through `.*` and `->*` and helper
  functions, derived-object base-class member-pointer fields, clang++/g++
  parity and native x86-64.  Negatives cover `!C0048` const/ref/noexcept/
  array/alias/return/plain-noexcept mismatches, `!C000B` noexcept addition,
  `!C0017` missing class type, `!C0029` const-receiver call, `!C005E`
  receiver ref-qualifier mismatch and `!C001F` nonconstant noexcept field
  specs.  Limits at that slice: qualified class names in `Class::*` field
  declarators, multi-star member-pointer fields (both covered by the next
  `ncc_cpp_mfqual_gate` item) and volatile-qualified function types remain
  unsupported.  New kdata scratch `W_FPM_MF`..`W_FPM_NOEXC` lives at
  `0xF0950`..`0xF0954`.

- **Qualified class names and multi-star member-pointer declarators**
  (`tools/ncc_cpp_mfqual_gate.sh`): `p_memptr_pending` lookahead now accepts
  qualified class chains (`A::B::*`, ending in `*`) and `p_memptr_parse`
  consumes them by resolving the first class through `qual_first_sym_lookup`
  and each intermediate nested class/typedef through `class_type_lookup`,
  validating struct/union kinds (`!C0017` on unknown/non-class segments);
  `p_at_funcptr_decl` similarly recognizes qualified parenthesized declarators.
  `p_ptr_suffix`, `pssfp`, `p_funcptr_type` and `p_funcptr_decl` all route
  through `p_memptr_parse`, so qualified member data/function pointer fields,
  locals/globals, typedef/using aliases and casts share one resolver.  In
  `pssfp`, every pointer star is counted in `W_FPM_STARS` (`0xF096D`) and the
  built `TY_MFUNC`/`TY_FUNC` type is wrapped with `ty_ptr` for each extra star,
  so `int (C::**p)()` and `int (**fp)(int)` fields build true
  pointer-to-member-pointer/pointer-to-function-pointer types (previously
  extra stars were ignored); `.*`/`->*` expression handling dereferences the
  extra pointer layer (`c.**field`), and `&Outer::Inner::member` walks
  qualified class prefixes before member/method lookup.  Positive coverage
  includes qualified nested-class member data/function pointer fields,
  double-star member-function and data member pointer fields, local/global
  and const calls, typedef/using aliases, host clang++/g++ parity and native
  x86-64; 12 negatives cover unknown/non-class/private qualified classes,
  missing `*`/`)`, invalid pointer-to-member-pointer calls and type
  mismatches, all rejected by both hosts.  Limits: pointer-level cv on
  intermediate stars and volatile-qualified function types remain unsupported;
  conversion of ordinary member pointers into multi-star pointer fields is not
  separately tightened beyond existing member-pointer conversion rules.

- **Member-pointer class conversion checking**
  (`tools/ncc_cpp_mptrclass_gate.sh`): `funcptr_conv_check` now saves its
  target/source types and runs `mptr_class_conv_check` after the
  function-pointer chain check.  The helper handles both `TY_MFUNC`
  (class in `TY_BASE`) and `TY_MEMPTR` (class in `TY_COUNT`) pairs:
  identical classes pass; a member pointer to base class `Base` converts
  implicitly to a member pointer to derived class `Derived` when `Base` is
  accessible; the reverse derived-to-base direction requires `static_cast`;
  unrelated-class implicit/static conversions are rejected (`!C0048`);
  C-style and `reinterpret_cast` casts may retype member-pointer classes.
  `class_base_access_check` factors the derived-to-base accessibility check
  out of `base_conv_check` (`effective_member_access` plus current-owner/
  friend/protected-derived rules -> `!C0058`) and is shared by both paths.
  Positive coverage includes implicit base->derived data and member-function
  pointer initialization/assignment/arguments/returns, `static_cast` in both
  directions, calls through converted receiver/member pointers, C-style and
  `reinterpret_cast` unrelated round trips, private-base conversion inside a
  derived member, clang++/g++ parity and native x86-64.  Negatives cover
  `!C0048` derived-to-base implicit, unrelated implicit data/member-function
  pointers, unrelated `static_cast`, field assignment, call argument and
  assignment-variable mismatches, and `!C0058` private-base implicit and
  `static_cast` conversions in both directions.  Limits: member-pointer
  conversion runtime offset adjustment for non-primary bases in multiple
  inheritance remains unsupported (primary-base conversions work); new kdata
  scratch `W_MPC_TGT`..`W_MPC_SC` lives at `0xF0955`..`0xF095A`.

- **Pointer-to-array and array-of-function-pointer parameter declarators**
  (`tools/ncc_cpp_ptrarray_gate.sh`): `p_funcptr_type` and `p_funcptr_decl`
  now parse parenthesized pointer declarators whose array suffix follows the
  closing `)`: `int (*a)[3]` (named), `int (*)[3]` (abstract), multi-
  dimensional `(*a)[2][3]`, and pointer-to-array typedef/using aliases.
  `p_funcptr_type` also parses an inner array suffix before `)`
  (`int (*a[3])(int)` / `int (*[3])(int)`), builds the array-of-function-
  pointer type after the outer parameter list, and parameter adjustment
  decays it to pointer-to-function-pointer; `p_funcptr_decl` accepts an
  unnamed abstract parameter declarator in parameter mode 4 and applies
  `ty_param_adj` before storage/symbol installation, so `pfu` and `fpof`
  handle unnamed pointer-to-array parameters and array-of-fp parameters in
  free functions, methods, constructors and out-of-line definitions.
  `p_funcptr_param_list` applies `ty_param_adj` to parenthesized parameter
  types and `p_param_suffix` dispatches `(*` declarators through
  `p_funcptr_type`, so function/member-function-pointer declarators, function
  typedef/using aliases, cast type-ids and struct field parameter lists all
  accept `int (*)[3]` parameters.  Local first declarators `int (*p)[N]` now
  parse through `p_funcptr_decl` as well.  `p_array_suffix` rejects empty
  inner array bounds (`int (*a)[3][]`; only the outermost dimension may be
  omitted) with `!C0048`.  New `ptr_array_conv_check` compares pointer-to-
  array bases structurally and is enforced by `px_cast_stack`
  (implicit/static conversions; C-style and reinterpret casts may retype) and
  `ty_match_score` (call arguments/overload ranking), rejecting inner-
  dimension mismatches with `!C0048`.  Positive coverage includes free/
  member/out-of-line methods and constructors with named/abstract pointer-to-
  array parameters, 2D array decay and body indexing, pointer-to-array
  typedef/using declarations, function typedef/using aliases with pointer-to-
  array and array-of-fp parameters, function/member-function pointer
  variables and struct fields whose parameter is `int (*)[3]`, named/abstract
  array-of-function-pointer parameters, local function-pointer arrays,
  clang++/g++ parity and native x86-64.  Twelve negatives cover `!C0048`
  inner-dimension mismatches in function pointers, direct calls, pointer-to-
  array initialization/assignment, function aliases, member pointers, struct
  fields and array-of-fp calls/elements, `!C0048` unsized inner bounds, and
  `!C000A` missing `)` syntax; host clang++/g++ are also required to reject
  every negative.  Limits: mixed declarators such as array-of-pointer-to-array
  `int (*a[2])[3]` and function-returning-pointer-to-array `int (*f())[3]`,
  and pointer-level cv-qualification/const element tracking on parenthesized
  pointer-to-array declarators are covered by
  `tools/ncc_cpp_ptrarray2_gate.sh` below; `static`/cv-qualified array bounds
  remain unsupported.  New kdata scratch `W_PAD_N` and `W_PAD_DIM` occupy
  `0xF095B`..`0xF0963` (`p_funcptr_type` keeps inner dimensions in stack
  locals for recursive parameter-list safety).

- **Pointer-to-array declarator follow-up: mixed arrays, function returns
  and pointer-level cv** (`tools/ncc_cpp_ptrarray2_gate.sh`):
  `p_funcptr_decl`/`p_funcptr_type` accept a trailing `[N]` after the closing
  `)` even when inner array dimensions were parsed before `)` (wrapping the
  pointer-to-array type and then the inner dimensions), so `int (*a[2])[3]`
  is an array-of-pointer-to-array and parameter mode 4 decays it to
  `int (**)[3]` through `ty_param_adj`, including typedef/using mixed array
  aliases such as `typedef int (*AP3[2])[3]` and
  `using UAP3 = int (*[2])[3]`.  `p_funcptr_decl`'s outer-function path
  checks for a trailing array suffix after the declarator `)` so
  `int (*f())[3]` declarations, prototypes and definitions build a
  pointer-to-array return type (installed as `SK_FUNC`/`SY_TYPE` for
  functions, or built as a `TY_FUNC` with parameter arena for typedef/using
  forms such as `typedef int (*FnPTAi(int))[3]` and
  `using UFnPTA0 = int (*())[3]`), and `p_funcptr_type` parses abstract
  function-type type-ids `int (*())[3]` inside using aliases/casts by
  parsing the parameter list inside the declarator parens and wrapping the
  pointer-to-array return type in `TY_FUNC`.  Base element const is captured
  at `p_funcptr_decl`/`p_funcptr_type` entry (`W_PA_BCONST`) and builds the
  initial pointer-to-array layer with `ty_ptr_const` (`const int (*p)[3]`,
  `const int (*a[2])[3]`, typedef/using aliases), so subscripting preserves
  constness and implicit conversions reject const dropping with `!C000B`;
  pointer-object const on `int (* const p)[3]` marks the symbol const, and
  using-alias pointer const propagates through `p_funcptr_type`'s TCMASK top
  layer into `W_TCONST`; extra pointer-to-pointer layers keep the existing
  per-layer DECMASK/TCMASK cv bits.  Positive coverage includes free-function
  pointer-to-array declarations/prototypes/definitions with calls and
  indexing, typedef/using function types returning pointer-to-array and
  their function pointers, pointer-to-array return aliases, mixed
  array-of-pointer-to-array locals/parameters/decay/aliases, const-element
  and const-pointer local/parameter/typedef/using conversions, host
  clang++/g++ parity and native x86-64.  Twelve negatives cover `!C0048`
  mixed parameter-decay/dimension and function typedef/using return
  mismatches, `!C000B` const-element mutation/const-drop initialization/call/
  return and const-pointer assignment (including a using alias), and
  `!C000A` missing `)` syntax, with host clang++/g++ rejecting every
  negative.  Limits at that slice: `static`/cv-qualified parameter array
  bounds (covered by the `ncc_arrbound_gate` item below), class member
  functions returning pointer-to-array (`int (*C::m())[3]`, covered by the
  `ncc_cpp_mempta_gate` item below) and direct nested function-pointer
  declarators returning pointer-to-array without a typedef alias
  (`int (*(*pf)(int))[3]`, covered by the `ncc_cpp_nestedpta_gate` item below)
  remained unsupported at that slice; brace initialization of
  directly declared mixed array-of-pointer-to-array objects is covered by the
  `ncc_cpp_ptabrace_gate` item above.  New kdata scratch
  `W_PA_BCONST`/`W_PA_OBCONST`/`W_PA_OUTERFN`/`W_PA_TMP` occupy
  `0xF0969`..`0xF096C`.

- **C parameter array qualifiers and `static` bounds**
  (`tools/ncc_arrbound_gate.sh`): `W_PARAM_BOUND` is set around
  `p_param_suffix` so `p_array_suffix` accepts optional `const`, `volatile`,
  `restrict` and `static` modifiers before a parameter array bound
  (`int a[static 3]`, `const int a[const 4]`, `[static const 5]`,
  `[const static 5]`); a `static` bound must be present and nonnegative
  (`!C0048`), while qualifiers outside parameter declarators remain rejected
  by normal constant-expression parsing.  `p_param_suffix` saves/restores the
  flag across recursive pointer/function-pointer parameter parsing and retains
  existing array-to-pointer parameter adjustment and prototypes/linking.
  Positive covers prototypes, definitions and calls with all modifier forms,
  clang/gcc C17 parity and native x86-64; 12 negatives cover missing, negative,
  floating and malformed bounds plus static/cv qualifiers in local/global
  arrays and unsized inner dimensions, rejected by both host C compilers.
  New scratch `W_PARAM_BOUND` at `0xF096E` and `W_PARR_STATIC` at `0xF096F`.

- **C17/C++ `#error`, `#line` and `__LINE__`**
  (`tools/ncc_preline_gate.sh`): `q2_directive` recognizes `#error` and
  `#line`; active `#error` reports `!C0062`, while skipped branches consume
  both directives without diagnostics or state changes.  `#line` parses a
  decimal digit-sequence `1..2147483647` (rejecting missing, signed, non-
  decimal or overflowing numbers) and an optional string-literal filename
  that is accepted and ignored, rejecting trailing junk/unterminated strings
  with `!C0063`; on success `L_LINE` is set to `number - 1` so consuming the
  newline makes the following logical line report the requested number.
  `scan_ident` recognizes `__LINE__` by length/hash and emits a clean 32-bit
  `K_INT` token carrying the current logical line (clearing stale
  `LL`/`UNS`/`VALH` suffix state), so it works in enum constants, array
  bounds, file-scope and block expressions.  Positive covers skipped
  malformed `#line`/active-looking `#error`, nested skipped conditionals,
  line directives with/without filenames, `__LINE__` in several contexts and
  ULL-suffix isolation, host clang/gcc C17 parity and native x86-64; 12
  negatives cover active/nested `#error` and malformed `#line`
  (missing/signed/non-decimal/trailing junk/unterminated/overflow) rejected
  by both host C compilers.  Limits: the filename is ignored for diagnostics
  (`!C` diagnostics stay on the logical source line), `#line` arguments are
  not macro-expanded at that slice (covered by `ncc_premacro_gate` below),
  comments around `#line` arguments/trailing comments are not parsed in
  directives at that slice (covered by `ncc_prelinec_gate` below),
  `__FILE__` is covered by `ncc_file_gate` below and `__DATE__`/`__TIME__`
  by `ncc_predefdt_gate` below.  No new kdata scratch words at that slice.

- **Predefined `__FILE__` and `#line` filename tracking**
  (`tools/ncc_file_gate.sh`): `q2_directive`'s `#line` parser now stores the
  optional string-literal filename through `file_reset`/`file_putc` into a
  packed 64-word buffer at `W_FILENM` (`0xF0989`..`0xF09C8`) with byte length
  in `W_FILELEN` (`0xF09C9`); a `#line` with no filename preserves the
  current filename, and escaped quote/backslash characters are retained.
  `scan_ident` recognizes `__FILE__` by length/hash (`0xFBF897BB`), copies
  the packed buffer into the token text and emits a `K_STRING` token with
  `L_LEN`/`L_VAL`, so `__FILE__` behaves as a `const char[]` string literal
  for values, `sizeof`, array/pointer initialization, indexing, pointer
  arithmetic and adjacent concatenation.  `ncc_compile` initializes the
  implementation-defined default filename `"ncc_input.c"` from packed
  `ncc_def_file` words.  Positive covers default/repeated/line-only `#line`
  filename changes, escaped quote syntax, `__FILE__` value/sizeof/array/
  pointer/concat/pointer arithmetic with host clang++/g++ parity and native
  x86-64; 10 negatives cover `__FILE__` assignment/call/index-call/sizeof
  assignment/class assignment and malformed `#line` filename/number forms
  rejected by both hosts.  Limits: macro-expanded `#line` arguments are
  covered by `ncc_premacro_gate` below, `__DATE__`/`__TIME__` by
  `ncc_predefdt_gate` below and full C escape decoding in `#line` filenames
  by `ncc_lineesc_gate` below; writable string-literal lvalue enforcement is
  covered by `ncc_strlit_const_gate` below.  New scratch
  `W_FILENM` (64 packed words) and `W_FILELEN` occupy `0xF0989`..`0xF09C9`.

- **Predefined `__DATE__` and `__TIME__` macros**
  (`tools/ncc_predefdt_gate.sh`): `ncc_compile` calls `ncc_dt_init` once
  after preprocessing; it reads VM `TICK` milliseconds, forms epoch
  `1700000000 + tick_ms/1000` (same epoch base as nan0s `time()`), calls
  existing `ni_localtime_core` to obtain tm fields (saving/restoring timeb
  `W_TM0`..`W_TF` scratch words) and stores year/month/day/hour/minute/second
  in `W_DT_Y`..`W_DT_S` (`0xF09DD`..`0xF09E2`). `scan_ident` recognizes
  `__DATE__`/`__TIME__` at length 8 by FNV hashes `0x7EDA4885`/`0x19A12DA0`
  and formats `K_STRING` tokens: space-padded `"Mmm dd yyyy"` and
  zero-padded `"hh:mm:ss"` via `ncc_fmt_date`/`ncc_fmt_time`; repeated uses
  in one translation unit share the snapshot and tokens participate in
  `sizeof`, adjacent concatenation and normal string expression/initializer
  paths. Positive validates fixed sizes 12/9/21, separators, month names,
  calendar ranges, zero-padded time ranges, NUL terminators and repeated-use
  consistency with identical boolean output on host clang++/g++ and native
  x86-64 (actual date/time values implementation-defined); 10 negatives
  cover mutation/compound assignment/increment of `__DATE__`/`__TIME__`
  (`!C0016`/`!C000B`), call/member misuse (`!C0008`/`!C0022`/`!C0048`) and
  redeclaration as identifiers (`!C0017`), rejected by both hosts. Limits:
  epoch is tick-anchored 2023-11-14T22:13:20Z plus uptime rather than host
  wall clock; new scratch `W_DT_Y`..`W_DT_S` at `0xF09DD`..`0xF09E2`.

- **Macro-expanded `#line` directive arguments**
  (`tools/ncc_premacro_gate.sh`): mpp `mp_directive` recognizes the `line`
  directive word before generic copying.  Active `#line` lines call
  `mp_expand_line`, which emits canonical `#line `, runs `mp_xscan` over the
  rest-of-line byte span with the macro table, stores the new output pointer,
  and copies the terminator through `mp_copy_line` while advancing
  `W_MPSRC`; inactive conditional branches leave the raw line for the q2 skip
  machinery.  This supports object-like and function-like macros in the line
  number and/or filename, line-only `#line` preserving the current filename,
  and skipped macro `#line` directives.  Positive covers object/function
  macro-expanded number and filename, second `#line` with macro filename,
  line-only macro number and inactive-branch macro `#line`, host clang++/g++
  parity and native x86-64; 10 negatives cover macro expansions producing
  signed/missing/non-numeric or non-string line/filename arguments and an
  unterminated filename (`!C0063`), rejected by both hosts.  Limits: comments
  around `#line` arguments and extra filename string tokens are covered by
  `ncc_prelinec_gate` below; macro expansion producing directive lines remains
  open/unchanged.  No new scratch words.

- **Comments around `#line` arguments and extra filename string tokens**
  (`tools/ncc_prelinec_gate.sh`): `q2_skipwsc` consumes spaces, tabs, CR,
  `//` line comments and `/* ... */` block comments up to newline/NUL and is
  used before the line number, between number and filename, and after the
  filename; unterminated block comments report `!C0063`.  After the first
  filename string, trailing comments/whitespace and extra adjacent string
  tokens are accepted and ignored while retaining the first filename string
  (matching host clang/g++ `#line` behavior); escaped quote/backslash remain
  literal inside strings and backslash-newline in a filename is rejected.
  Positive covers block/line comments before/after number and filename,
  line-only comment preserving the filename, trailing comments after quoted
  and extra adjacent string pieces, host clang++/g++ parity and native
  x86-64; 10 negatives cover unterminated block comments, comment-split
  number digits, missing number after comment, signed/invalid number and
  non-string filename after comments, unterminated filename after comment
  and unterminated escaped filename (`!C0063`), all rejected by both hosts.
  Limits: comments between `#` and the directive keyword, comments in other
  directive families and adjacent filename string concatenation remain
  open/unchanged.  No new scratch words.

- **Prefixed `u8`/`u`/`U` string and character literals**
  (`tools/ncc_prefstr_gate.sh`): `lx_lex` recognizes `u8"..."`/`u8'...'`,
  `u"..."`/`u'...'` and `U"..."`/`U'...'` only when the quote immediately
  follows the prefix, leaving identifiers such as `u8`, `u8x`, `u`, `U` and
  `L1` intact; new token kinds `K_U16STRING`/`K_U32STRING` and
  `K_CHAR8`/`K_CHAR16`/`K_CHAR32` carry the element types.  `W_LEXWIDE`
  carries the active encoding; `scan_string` counts decoded codepoints and
  UTF-16 code units (surrogate pairs for >U+FFFF) including raw UTF-8 source
  sequences, and `str_add_cur_wide` emits 4-byte L/U code units or UTF-16LE u
  code units with matching NUL terminators while string-pool copy lengths
  come from `W_STRP` deltas.  `scan_char` decodes raw UTF-8 in L/u/U literals
  and rejects ordinary/u8 non-basic UCN codepoints, unrepresentable u16
  values and unterminated literals (`!C0064`/`!C0005`); parser primaries type
  u8 as char, u as char16_t (`unsigned short`), U as char32_t
  (`unsigned int`) and L as wchar_t/int; unsized arrays infer exact counts,
  wrong array base prefixes reject with `!C0061`, adjacent same-prefix
  literals concatenate in expressions/sizeof, and `sizeof`/struct-member
  initialization handle wide/prefix literals including parenthesized
  narrow/u8 (fixing the prior `W_STRLIT` off-by-one).  mpp `mp_encprefix`
  protects encoding prefixes before quotes in `mp_scan`/`mp_xscan` so macros
  named `u8`/`u`/`U`/`L` do not expand inside prefixed literals.  Positive
  covers `#define u8/u/U` macros plus prefixed literals, raw/UCN
  UTF-8/UTF-16/UTF-32 encoding, surrogate pairs, global/local/struct arrays,
  adjacent same-prefix literals, parenthesized and direct sizeof,
  char16_t/char32_t/u8 char literals, host clang++/g++ C++17 parity and native
  x86-64; 10 negatives cover unrepresentable u8/u16 chars, unterminated
  prefixed literals and wrong array base prefixes rejected by both hosts.
  Limits: raw string literals (`R`/`u8R`/etc) are covered by
  `ncc_rawstr_gate` below; mixed-prefix adjacency and adjacent literals in
  declaration initializers are covered by `ncc_adjstr_gate` below.  No new
  kdata scratch words.

- **Adjacent string literal concatenation across encodings and in
  initializers** (`tools/ncc_adjstr_gate.sh`): the lexer distinguishes `u8`
  string literals (`K_U8STRING`) from ordinary strings (`K_STRING`);
  `p_str_seq_target` validates C++17 compatibility (ordinary with any prefix
  in either order, same non-ordinary prefix, or conflicting u8/u/U/L
  prefixes reporting `!C0061`) and stores the result kind in `W_STR_KIND`
  (`0xF09CA`).  `p_str_seq_encode` consumes mixed sequences and re-encodes
  every piece at the selected width (1/2/4) via `str_add_cur_wide` with an
  explicit width; `p_str_seq_count` measures decoded code units for unsized
  array inference with `str_text_units` (including UTF-16 surrogate pairs
  for 4-byte UTF-8).  Expression primaries, `sizeof`, global/local
  declarations, struct/braced array element initialization and
  `p_infer_str_array` all use these validated helpers and reject mismatched
  array base types with `!C0061`.  Positive covers mixed ordinary+u8/u/U/L
  expressions, `sizeof`, unsized/global/local/fixed/struct arrays, mixed
  prefix orders, UCN/UTF-8 surrogate encoding across pieces, host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover incompatible
  prefix pairs/chains and char/u16/u32/short array mismatches (`!C0061`)
  rejected by both hosts.  Limits: raw string literals are covered by
  `ncc_rawstr_gate` below, while concatenation involving character literal
  prefixes remains unchanged/unsupported; new scratch `W_STR_KIND` at
  `0xF09CA`.

- **Raw string literals (`R"delim(...)delim"`)**
  (`tools/ncc_rawstr_gate.sh`): `lx_lex` recognizes `R"`, `LR"`, `uR"`,
  `UR"` and `u8R"` only when the quote immediately follows; `scan_raw_string`
  parses empty..16-char delimiters rejecting space/tab/VT/FF/CR/LF, `)` and
  `\`, copies literal content without escape/UCN processing, normalizes
  CRLF/CR to LF, tracks line numbers and decoded UTF-16/UTF-32 units, and
  emits matching `K_STRING`/`K_U8STRING`/`K_WSTRING`/`K_U16STRING`/
  `K_U32STRING` tokens that participate in adjacent concatenation.
  `W_RAWDEL` (16 words `0xF09CB`..`0xF09DA`) and `W_RAWLEN` (`0xF09DB`) hold
  the delimiter.  mpp `mp_raw_end` identifies complete raw literals on
  pointer spans; `mp_scan`/`mp_xscan` copy them atomically, `mpe_b_l` skips
  raw strings in function-like macro bodies and `mec_arg_l` collects raw
  strings atomically (`W_RAWEND` `0xF09DC`), so raw content resists macro
  expansion and parameter substitution and arguments may contain embedded
  quotes/commas. Positive covers ordinary/custom/quote/empty/16-char
  delimiters, multiline CRLF normalization, literal backslash/UCN text,
  u8R/uR/UR/LR UTF-16/32 encodings, macro-expanded/argument raw strings,
  global/struct arrays, identifier prefixes, adjacent concatenation, host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover
  unterminated/mismatched strings, overlong delimiters, invalid delimiter
  characters (space/backslash/newline/) and missing closing sequences
  (`!C0005`), rejected by both hosts. Limits: raw literals longer than the
  existing 255-byte token text buffer remain truncated like other string
  literals; no other new scratch words.

- **Lexer `L`-prefix identifier disambiguation** (`tools/ncc_lexident_gate.sh`):
  `lx_lex` probes wide string/character prefixes `L"..."`/`L'...'` with
  `peekn`, which leaves `r1` holding the character after `L`; the non-wide
  path now reloads `r1` from `L_CH` before the `digit10`/`ident0` dispatch.
  Identifiers starting with `L` followed by a digit (`L0`, `L1`, `L2x`, ...)
  are therefore scanned as identifiers instead of being misrouted into the
  numeric scanner, while `L"..."` and `L'...'` literals keep their existing
  path.  Positive covers L-digit identifiers as struct tags/members, enum
  constants, globals, parameters, locals and arrays plus wide string/char
  literals, with host clang/gcc C17 parity and native x86-64; 10 negatives
  cover undeclared L-identifiers, unknown type/member, member/index/call
  misuse on int and missing operands rejected by both host C compilers.  No
  new kdata scratch words.

- **Operator and conversion-operator `__func__` names**
  (`tools/ncc_cpp_opfnname_gate.sh`): `fn_operator_name` recognizes the
  synthetic method-name suffixes emitted by `op_token_set` (`op` + `0x80+id`),
  `p_opasgn_name` (`asgn`) and `conv_tok_set` (`cv` + four hex type-id digits)
  for both free functions and methods.  It writes `operator` plus the suffix
  spelling from a 36-entry table covering `operator=`, all binary/unary/
  compound/inc/dec/arrow/logical/subscript/call forms, or `operator ` plus a
  canonical type spelling for conversion operators (builtin names via
  `tinfo_builtin_name`, tagged class/enum names via `fn_class_tag_name`,
  pointers/references with host-compatible ` *`/` &` spacing).  Frame writes
  use `fn_append_packed`/`fn_append_bytes`/`fn_append_cstr`/`fn_append_byte`
  with explicit `W_FN_OFF` offsets and `ADDI`-based negative stack addressing
  (direct negative `LD`/`ST` immediates are zero-extended by the NaN16 core).
  Positive covers all 16 binary operators, 10 compound assignments,
  unary/inc/dec/arrow/logical/subscript/call/assignment operators, builtin/
  pointer/reference/class conversion operators, free operators and
  out-of-line operator/conversion definitions, host clang++/g++ parity and
  native x86-64; 10 negatives cover invalid operator name, free conversion
  operator, wrong-class out-of-line conversion, static operator, invalid
  conversion array target, const `__func__` assignment in operator methods,
  missing explicit conversion call, default `operator[]` parameter and
  `__func__` used as a member, rejected by both host C++ compilers.  Limits:
  conversion target pretty-printing covers builtins, tagged class/enum types
  and pointer/reference layering without const qualifiers/arrays/functions in
  the target spelling; overload lookup and call semantics are unchanged.  New
  kdata scratch `W_FN_OFF` at `0xF0970`.

- **Universal character names (UCN) in identifiers and literals**
  (`tools/ncc_ucn_gate.sh`): `lex_ucn_digits` parses `\uXXXX`/`\UXXXXXXXX`
  with strict hex digit counts; `lex_ucn_validate` rejects signed overflow,
  values above `0x10FFFF` and UTF-16 surrogates with `!C0064`; `lex_ucn_store`
  encodes validated codepoints to UTF-8 in `W_UCN_BYTES`/`W_UCN_LEN`.
  `lex_esc` accepts `u`/`U` escapes in string/char literals and `scan_string`
  emits all UTF-8 bytes through `txt_put_ucn`, while `str_add_cur_wide`
  decodes UTF-8 into 4-byte `wchar_t` elements (including raw UTF-8 source
  text); wide string `TK_VAL` records decoded character counts
  (`W_STR_CNT`) so unsized `wchar_t` array inference and `p_wstr_init` copy
  lengths match host semantics.  `scan_ident` accepts leading/embedded UCN
  escapes (`lex_ident_ucn` requires codepoints `>=0xA0` and hashes/emits
  canonical UTF-8 bytes via `ident_put_ucn`) and raw UTF-8 bytes (`ident0`
  accepts bytes `>=128`), so UCN and raw-UTF-8 spellings resolve to the same
  symbol.  Positive covers UCN/raw identifiers, narrow UTF-8 strings, wide
  strings/chars, raw UTF-8 string/array sizes, basic-char escapes, `sizeof`
  and mixed spellings with host clang++/g++ C++17 parity and native x86-64;
  12 negatives cover malformed hex/counts, surrogates, values above
  `0x10FFFF`, basic `\u0061`/`\u002B` identifiers, non-UCN backslash
  identifiers and char escapes rejected by both host C++ compilers.  Limits:
  identifier UCN validation checks basic/range/surrogate rules rather than
  full Unicode XID_Start/XID_Continue categories; the trigraph translation
  policy is covered by `ncc_trigraph_gate` below, while UCN inside
  preprocessor macro names is covered by `ncc_ucnmac_gate` below and
  `u8`/`u`/`U` literal prefixes by `ncc_prefstr_gate` above.
  New kdata scratch `W_UCN_LEN`/`W_UCN_BYTES`/`W_STR_CNT` occupy
  `0xF0971`..`0xF0973`.

- **Universal character names in preprocessor macro names**
  (`tools/ncc_ucnmac_gate.sh`): mpp `mp_id0`/`mp_idc` accept raw UTF-8
  identifier bytes (`>=128`), and `mp_try_ucn` decodes valid identifier
  `\uXXXX`/`\UXXXXXXXX` escapes (codepoint `>=0xA0`, non-surrogate,
  `<=0x10FFFF`) to canonical UTF-8 while preserving the scanner's `r4`/`r5`
  destination/length registers.  `mp_ident`/`mp_xscan` token scanning,
  `mp_read_word` (`#define`/`#undef`/`#ifdef`/`#ifndef`) and `xs_defined`
  (`#if defined`, including paren form) consume UCN escapes and use the
  canonical UTF-8 spelling for macro-table lookup, matching both raw and UCN
  spellings; unmatched identifiers are copied in canonical UTF-8.  Macro
  replacement bodies referencing UCN-named macros canonicalize on rescan,
  function-like UCN macro names parse and invoke, and `#undef` removes
  canonical names.  Invalid/basic/surrogate/out-of-range UCNs in macro
  directives emit a stray backslash so the lexer reports `!C0064` (invalid
  source/body escapes remain in the output stream for the lexer).  Positive
  covers object-like/function-like UCN macro names, leading and embedded
  UCNs, raw UTF-8 definitions with UCN uses, raw/UCN `#ifdef`, `defined()`
  with both spellings, body references to UCN macros, raw `#undef` and macro
  arguments with host clang++/g++ C++17 parity and native x86-64; 10
  negatives cover invalid/basic/surrogate/out-of-range UCNs in
  `#define`/`#undef`/`#ifdef`/`defined()` (`!C0064`), use after `#undef` and
  function-like UCN macro without parentheses (`!C0006`), and too few
  arguments (`!C0007`), rejected by both hosts.  Limits: UCN escapes in
  function-like macro parameter names are covered by `ncc_ucnparam_gate`
  below; no new scratch words.

- **Universal character names in function-like macro parameters**
  (`tools/ncc_ucnparam_gate.sh`): `mp_take_ident` scans a canonical
  identifier from an arbitrary source span (raw UTF-8 bytes and valid
  `\uXXXX`/`\UXXXXXXXX` escapes) into a byte buffer, returning the new source
  pointer and canonical length.  `mp_define_func` uses it to canonicalize
  parameter names into parameter slots (22-byte cap); `mpe_b_ident`/
  `mpe_bi_scanned` and `mpe_hs_name` canonicalize replacement-body parameter
  references, so parameter substitution and `#` stringification work with
  raw or UCN spellings in definitions, bodies and multi-parameter lists;
  unmatched body identifiers are copied in canonical UTF-8.  Invalid
  parameter-list characters/UCNs preserve a character in the output for the
  lexer (`!C0064` for bad UCNs), while invalid body UCNs keep their backslash
  for lexer validation.  Positive covers UCN/raw parameter names, mixed body
  spellings, multiple parameters, stringification and host clang++/g++ C++17
  parity/native x86-64; 10 negatives cover invalid/basic/surrogate/
  out-of-range UCNs in parameter lists (`!C0064`), too few arguments
  (`!C0007`), function-like macros used without parens and undeclared
  parameter references in the body (`!C0006`), and invalid body UCNs
  (`!C0064`), rejected by both hosts.  Limits: duplicate canonical parameter
  names and `##` token pasting with UCN parameter names are covered by
  `ncc_ucndup_gate` below; no new scratch words.

- **Canonical duplicate macro parameters and UCN token pasting**
  (`tools/ncc_ucndup_gate.sh`): `mp_define_func` canonicalizes each
  parameter via `mp_take_ident` and checks it against the existing canonical
  parameter table through `mp_param_find` (temporarily exposing the current
  count in the entry header); duplicate names after UCN/raw UTF-8
  canonicalization append an invalid `@` to preprocessed output so the
  lexer reports `!C001E` instead of accepting the redefinition, while
  inactive conditional definitions remain skipped and `#undef` permits a
  fresh definition.  Positive covers UCN/raw parameter names, `##` pasting
  with UCN parameter names (`CAT(a,\u03b1) a ## \u03b1`, UCN-only
  parameters and `pre_mid`), `#` stringification, distinct raw UTF-8+UCN
  parameters, skipped duplicate in `#if 0` and legal `#undef`/`#define`
  reuse with host clang++/g++ C++17 parity and native x86-64; 10 negatives
  cover adjacent/non-adjacent ASCII duplicates, UCN self/repeated
  duplicates, raw UTF-8 vs UCN in both directions, mixed ASCII+raw/UCN
  canonical duplicates, duplicate with `##` body, duplicate before `...`
  and duplicate among eight parameters (`!C001E`), rejected by both hosts.
  Limits: parameter slots retain the existing 22-byte canonical name cap;
  no new scratch words.

- **Class member functions returning pointer-to-array**
  (`tools/ncc_cpp_mempta_gate.sh`): `p_at_inline_pta` detects in-class
  `int (*m(params))[N]` method declarators and routes them through the normal
  method deferral path, storing the pending flag in defer entry word 157;
  `p_at_out_member_pta` detects out-of-line
  `int (*Class[::Nested]::name(params))[N]` definitions and resolves the
  qualified class chain before calling `p_method_define`.  `p_func` gains a
  `W_PTA_PENDING` hook after trailing method specifiers: it consumes the outer
  `)` and parses the trailing `[N]` suffix with `p_array_suffix`, wraps the
  return type with `ty_ptr` before signature recording and body emission, and
  keeps const/static/noexcept method handling.  `p_set_call_result` now copies
  scalar/pointer return types into `W_LTYPE`, so direct indexing/sizeof of
  member-call results (`c.m()[0][i]`, `sizeof(*c.get(0))`) works.  Positive
  covers in-class and out-of-line definitions, prototypes, const/static
  members, nested classes, indexing and sizeof with host clang++/g++ parity
  and native x86-64; 10 negatives cover missing semicolon/bracket/array-end,
  wrong return dimension/pointer/string conversions, undeclared names and
  unknown class/member definitions rejected by both hosts.  Limits:
  base element const on pointer-to-array returns is covered by
  `ncc_cpp_ptaretconst_gate` below; new scratch `W_PTA_PENDING` at
  `0xF0974`.

- **Direct nested function-pointer declarators returning pointer-to-array**
  (`tools/ncc_cpp_nestedpta_gate.sh`): `p_funcptr_decl` detects the inner
  parenthesized `(*name)` opening after the initial outer star in
  `int (*(*name)(params))[N]`, consumes the inner star, records the
  base-element const flag in `W_NPTA_C`, and marks `W_NPTA`.  After the
  parameter list and optional qualifiers, the `W_NPTA` hook consumes the outer
  grouping `)`, parses the trailing `[N]` suffix with `p_array_suffix`, wraps
  the return type with `ty_ptr` (or `ty_ptr_const` for const base elements)
  and then builds `TY_FUNC` once.  Coverage includes global/local/static
  declarations, named typedef aliases, arrays of such nested function
  pointers, parameters/prototypes, const-return functions, direct
  calls/indexing/`sizeof` and assignment.  `p_funcptr_init` now preserves
  `W_FPTR_TYPE` on the stack across initializer expression parsing so
  initializers invoking a function pointer (`int (*r)[3] = gpf(1)`) keep the
  declared type instead of the callee pointer type clobbering it.  Positive
  has host clang++/g++ parity and native x86-64; 10 negatives cover return
  dimension, const-drop, parameter and cast/pointer conversions plus missing
  outer `)`/`]` syntax, rejected by both hosts.  Limits: struct field members
  (separate `pssfp` parser, covered by the `ncc_cpp_ptafield_gate` item below),
  abstract `using`/cast type-ids (`p_funcptr_type`, covered by the
  `ncc_cpp_nestedptatype_gate` item below), inner pointer qualifiers/const
  (inner top-level star qualifiers are covered by
  `ncc_cpp_nestedptacv_gate` below; deeper/multi-layer qualifiers in direct
  `p_funcptr_decl` declarations are covered by
  `ncc_cpp_nestedptamulti_gate` below) and nested member-function-pointer
  forms remain open.  New scratch `W_NPTA`/`W_NPTA_C` occupy
  `0xF0975`..`0xF0976`.

- **Abstract/cast type-id form of nested function-pointer declarators
  returning pointer-to-array** (`tools/ncc_cpp_nestedptatype_gate.sh`):
  `p_funcptr_type` detects the inner grouping `(` followed by `*` after the
  initial outer star in abstract declarators such as
  `int (*(*)(int))[3]`, accepts an optional inner name, parses the parameter
  list with `TCMASK`/`TCBIT`/`PA_BCONST` save/restore, consumes the outer `)`
  and trailing `[N]` suffix with `p_array_suffix`, wraps the return type with
  `ty_ptr` or `ty_ptr_const`, builds `TY_FUNC`, and lets the normal
  pointer-layer wrapper produce the pointer-to-function type.  Also fixes the
  existing negative-offset restore reads in `p_funcptr_type`'s parameter-list
  state save/restore to use `ADDI` + `LD` (negative direct `LD`/`ST`
  immediates are zero-extended), so const base elements survive parameter
  parsing and const function-type aliases such as `const int (*())[3]` retain
  their pointee const.  Positive covers `using` aliases (plain and const
  return), initialization from functions, alias parameters, functions
  returning pointer-to-array with alias parameters, `static_cast` and C-style
  casts to abstract nested type-ids, recursive abstract parameter type aliases,
  const function-type alias function pointers, calls/indexing/`sizeof` and
  assignment with host clang++/g++ parity and native x86-64; 10 negatives cover
  missing inner star/parentheses/bracket diagnostics and mismatched return
  dimension/parameter/const or invalid `static_cast` conversions, rejected by
  both hosts.  Limits: struct field members remain on the separate `pssfp`
  path (covered by the `ncc_cpp_ptafield_gate` item below); direct named nested
  PTA parameters in PTA-returning function definitions (p_funcptr_decl
  recursion, covered by the `ncc_cpp_ptaparam_gate` item below), inner pointer
  qualifiers/const (inner top-level star qualifiers are covered by
  `ncc_cpp_nestedptacv_gate` below; deeper/multi-layer qualifiers in
  `p_funcptr_type` abstract/cast forms are covered by
  `ncc_cpp_nestedptamultitype_gate` below, as are direct `p_funcptr_decl`
  forms via `ncc_cpp_nestedptamulti_gate` below) and nested
  member-function-pointer forms are covered by `ncc_cpp_mfnpta_gate` below.
  No new scratch words.

- **Struct/class data member fields with pointer-to-array and nested
  function-pointer PTA declarators** (`tools/ncc_cpp_ptafield_gate.sh`):
  `pssfp` now accepts plain pointer-to-array data members (`int (*p)[3]`,
  `const int (*cp)[3]`) by checking for a trailing `[` after the declarator
  grouping, parsing the suffix with `p_array_suffix` and wrapping with
  `ty_ptr`/`ty_ptr_const`; it detects nested direct function-pointer PTA
  fields (`int (*(*f)(int))[3]`) after the outer star via `W_FPM_NPTA`, closes
  the outer grouping and parses `[N]` before building `TY_FUNC`; base-element
  const is saved in `W_FPM_BCONST`.  Optional inner array suffixes after the
  field name are stored in `W_FPM_PADN`/`W_FPM_PADD` and wrapped with
  `ty_array`, covering arrays of pointer-to-array fields and arrays of nested
  function-pointer-to-PTA fields.  Positive covers struct/class/nested-struct
  fields, base-const fields, default member initializers, copy initialization,
  calls/indexing/`sizeof` with host clang++/g++ parity and native x86-64; 10
  negatives cover missing brackets/parentheses, malformed nested grouping,
  dimension/parameter mismatches, const-drop assignments and nested
  const-return mismatches rejected by both hosts.  Limits at that slice:
  top-level pointer-object const field declarators (`int (* const p)[3]`),
  static data members with parenthesized pointer-to-array declarators, inner
  pointer qualifiers/const and nested member-function-pointer PTA forms
  remain open (pointer-object and inner pointer-layer qualifiers are
  addressed by `ncc_cpp_ptafqual_gate` below, static pointer-to-array data
  members by `ncc_cpp_staticpta_gate`, and nested member-function-pointer
  PTA fields by `ncc_cpp_mfnpta_gate` below).  New scratch
  `W_FPM_BCONST`/`W_FPM_NPTA`/`W_FPM_PADN`/`W_FPM_PADD` occupy
  `0xF0977`..`0xF0981`.

- **Function definitions returning pointer-to-array with pointer-to-array
  parameters** (`tools/ncc_cpp_ptaparam_gate.sh`): `fpof_param_l` saves the
  outer `p_funcptr_decl` declarator state on the stack before recursively
  calling `p_funcptr_decl` mode 4 for a parenthesized parameter declarator and
  restores it in reverse order afterwards; the recursive outputs
  `W_TY_BASE`/`W_FPTR_TYPE` are held in new scratch `W_FP_PBASE`/`W_FP_PTYPE`
  across the restore and republished for the parameter record.  This allows
  named nested function-pointer-to-PTA parameters (`int (*(*cb)(int))[3]`) and
  plain pointer-to-array parameters (`int (*p)[3]`) in definitions returning
  pointer-to-array, multiple such parameters, prototypes and definitions,
  const-returning nested parameter functions, calls/indexing/`sizeof` with
  host clang++/g++ parity and native x86-64; 10 negatives cover
  parameter/return dimension and const mismatches, wrong function-pointer
  types, missing parentheses/brackets and const-drop in bodies rejected by
  both hosts.  Limits: nesting deeper than one `p_funcptr_decl` recursion
  level and pointer-object const/qualifiers on nested parameters remain open.
  New scratch `W_FP_PBASE`/`W_FP_PTYPE` occupy `0xF0982`..`0xF0983`.

- **Pointer cv-qualifiers in pointer-to-array and function-pointer fields**
  (`tools/ncc_cpp_ptafqual_gate.sh`): `pssfp_qual_note` consumes optional
  `const`/`volatile`/`restrict` qualifiers after each pointer star in
  parenthesized struct/class field declarators through `p_fp_ptr_quals`,
  records per-layer `const` bits in `W_FPM_DECMASK`/`W_FPM_DECBIT`
  (`0xF0984`/`0xF0985`) and leaves the last star's `const` as the top-level
  object flag in `W_FPM_OBJCONST` (`0xF0986`).  `pssfp_nm` applies that
  flag as the existing member `SY_USED` const bit, so reassigning
  `int (* const p)[3]`, `int (* const f)(int)`,
  `int (M::* const mp)() const` or `int (* const a[2])[3]` elements reports
  `!C000B`, including through inheritance.  Plain pointer-to-array,
  function-pointer and member-function-pointer paths build the first parsed
  star as the base pointer and wrap remaining layers with `ty_ptr_const`
  when the inner pointer layer is `const` (otherwise `ty_ptr`), covering
  inner pointer const (`int (* const *pp)[3]`, `int (** const qq)[3]`,
  `int (* const * const both)[3]`, `int (* const *fp)(int)`) and integrating
  with `ptr_const_check`/dereference constness.  Positive covers
  top-level/base/inner const combinations, const function and member-function
  pointer fields, array-of-const-pointer fields, default/constructor/
  aggregate/copy initialization, valid inner-pointer and pointee writes,
  `sizeof`, host clang++/g++ parity and native x86-64; 10 negatives cover
  const field reassignment, inherited const fields, writes through pointer-
  to-const-pointer and pointer-to-const-function-pointer fields, implicit
  inner-const conversion drops, const function/member-function pointer
  reassignment and const array element assignments rejected by both hosts
  with `!C000B`.  Limits: nested member-function-pointer PTA forms are
  covered by `ncc_cpp_mfnpta_gate` below and non-const-aware
  `volatile`/`restrict` enforcement remains open; qualifiers inside nested
  direct function-pointer PTA fields are covered by
  `ncc_cpp_nestedptacv_gate` below, and static data members with
  parenthesized pointer-to-array declarators are covered by
  `ncc_cpp_staticpta_gate` below.  New scratch
  `W_FPM_DECMASK`/`W_FPM_DECBIT`/`W_FPM_OBJCONST` occupy
  `0xF0984`..`0xF0986`.

- **Pointer qualifiers inside direct nested function-pointer PTA declarators**
  (`tools/ncc_cpp_nestedptacv_gate.sh`): `p_funcptr_decl` consumes qualifiers
  after the inner top-level star in `int (*(* const name)(...))[N]` via
  `p_fp_ptr_quals` and stores the result in `W_FP_OBJ_CONST`, so existing
  symbol const marking rejects reassignment of global/local/static/typedef/
  parameter nested function pointers and accepts non-const ones.
  `p_funcptr_type` consumes the same inner-star qualifiers and writes their
  const flag into `W_FP_TCMASK` bit 0 for alias/type-id `W_TCONST`
  propagation (`using U = int (*(* const)(int))[3]`, casts), and `pssfp`
  consumes them through `pssfp_qual_note` to update `W_FPM_OBJCONST` for
  direct/inherited member-field constness.  Positive covers global/local/
  static/array declarations, struct fields, inherited fields, constructor/
  default/copy initialization, named/using aliases, casts, const nested
  parameters, calls/indexing/`sizeof`, valid non-const reassignment, host
  clang++/g++ parity and native x86-64; 10 negatives cover const
  reassignment for global/local/static/field/inherited/typedef/using/
  parameter forms (`!C000B`) and const-return conversion mismatches
  (`!C0048`), rejected by both hosts.  Limits: nested member-function-pointer
  PTA forms remain open; multi-star/pointer-to-const-pointer nested groupings
  in direct `p_funcptr_decl` declarations (for example
  `int (*(* const *pp)(int))[3]`) are covered by
  `ncc_cpp_nestedptamulti_gate` below, multi-star abstract/cast forms by
  `ncc_cpp_nestedptamultitype_gate` below and struct-field forms by
  `ncc_cpp_ptafieldmulti_gate` below; static data members with parenthesized
  pointer-to-array declarators are covered by `ncc_cpp_staticpta_gate` below.
  No new scratch words.

- **Static data members with parenthesized pointer-to-array declarators**
  (`tools/ncc_cpp_staticpta_gate.sh`): `pssfp` records whether the field
  declaration began with `static` in new scratch `W_FPM_STATIC` (`0xF0987`);
  when a parenthesized field declarator finishes, static declarations branch
  to the existing `pss_static_have_type` path to allocate global storage,
  apply an optional initializer, and append a `0x40000000` static
  member-table entry without changing class layout.  On the file-scope side,
  `p_at_out_static_ptr` detects `(* [qualifiers] Class[::Nested]::name`
  definitions before `p_funcptr_decl`, and `pde_out_static_ptr` resolves the
  qualified class chain, looks up the existing static member through
  `p_member_lookup`, consumes the outer `)` and required trailing `[N]`
  suffix, verifies structural type and pointer-pointee const compatibility
  with `ty_constcast_same`/`ty_ptr_is_const`, and reuses `pde_st_ok` for the
  optional initializer/store/semicolon path.  Positive covers in-class
  declarations, out-of-line initialized and zero definitions, `inline static`
  initializers, const pointee and const pointer fields, nested classes,
  private friend access, qualified/object/arrow/bare reads, valid non-const
  retargeting, writes through mutable pointers and blocked writes through
  pointer-to-const, `sizeof`, host clang++/g++ parity and native x86-64; 10
  negatives cover private access (`!C0058`), const pointer/pointee/inline
  const mutation (`!C000B`), dimension/const mismatches, defining a
  non-static member, wrong initializer type (`!C0048`), and missing trailing
  suffix/closing parenthesis (`!C000A`), all rejected by both hosts.  Limits
  at that slice: arrays of parenthesized static pointer-to-array members,
  out-of-line parenthesized static function-pointer/member-pointer definitions
  and pointer-to-member declarators remain open (out-of-line static
  function-pointer definitions are covered by the `ncc_cpp_staticfp_gate`
  item below, and static pointer-to-array/function-pointer arrays by
  `ncc_cpp_staticarr_gate` below).  New scratch `W_FPM_STATIC` occupies
  `0xF0987`.

- **Out-of-line static function-pointer data member definitions**
  (`tools/ncc_cpp_staticfp_gate.sh`): `pde_out_static_ptr` now recognizes a
  trailing function-pointer parameter list after the member grouping `)` by
  parsing it with `p_funcptr_param_list`, building `TY_FUNC` with
  `ty_func_set_params` (plus the variadic marker when present), and wrapping
  it in `ty_ptr` before the existing structural/pointee const compatibility
  checks.  The pointer-object `const` qualifier after the outer star is
  captured in new scratch `W_FPM_OUTCONST` (`0xF0988`) and compared against
  the declared member's normalized `W_MS_MCONST` const marker, rejecting
  omitted or repeated `const` on out-of-line definitions.  Positive covers
  out-of-line definitions with one/two parameters, const pointer fields,
  inline `static` initializers, zero-initialized definitions, nested-class
  definitions, private friend access, qualified/object/arrow/bare `(*fp)`
  calls, valid non-const retargeting, `sizeof`, host clang++/g++ parity and
  native x86-64; 10 negatives cover private access (`!C0058`), const pointer
  mutation (`!C000B`), signature/initializer/non-static/missing-member/const
  mismatch (`!C0048`), missing parameter list (`!C000A`) and missing closing
  parenthesis (`!C0017`), all rejected by both hosts.  Limits: static
  function-pointer return-type cv matching is covered by
  `ncc_cpp_staticfpret_gate` below; arrays of static
  function-pointer members are covered by `ncc_cpp_staticarr_gate` below,
  member-function-pointer parenthesized static definitions by
  `ncc_cpp_staticmfp_gate` below, and direct unparenthesized
  `S::fp(...)`/bare `fp(...)` calls by `ncc_cpp_fpcall_gate` below.  New
  scratch `W_FPM_OUTCONST` occupies `0xF0988`.

- **Arrays of static pointer-to-array and function-pointer data members**
  (`tools/ncc_cpp_staticarr_gate.sh`): `pss_static_have_type` and the shared
  `pde_st_ok` static initializer path route `= { ... }` initializers for
  `TY_ARRAY` members through `p_init_braced` with the existing global storage
  address, covering inline static and out-of-line pointer/function-pointer
  arrays without the scalar assignment path.  `pde_out_static_ptr` parses
  optional inner dimensions after the member name into
  `W_FPM_PADD`/`W_FPM_PADN`, builds the trailing PTA or function-pointer type
  (including outer-star `const` matching via `W_FPM_OUTCONST`/`W_MS_MCONST`),
  then wraps inner dimensions in reverse with `ty_array` before structural
  and pointee-const validation.  Positive covers out-of-line and inline
  static arrays of pointer-to-array, const pointers, pointer-to-const arrays,
  pointer-to-function and two-parameter function pointers, nested-class
  arrays, private friend and bare-method access, dot/arrow/qualified
  indexing, calls, `sizeof`, valid retargeting and pointer-to-const write
  protection, host clang++/g++ parity and native x86-64; 10 negatives cover
  private access (`!C0058`), const pointer/pointee and inline const mutation
  (`!C000B`), inner/trailing dimension, function-signature, non-static and
  const mismatch mistakes (`!C0048`), and missing trailing suffix (`!C000A`),
  rejected by both hosts.  Limits: return-type cv matching is covered by
  `ncc_cpp_staticfpret_gate` below and multidimensional static arrays
  beyond eight inner dimensions remain open;
  static member-function-pointer array definitions are covered by
  `ncc_cpp_staticmfp_gate` below, and direct unparenthesized calls through
  static/instance function-pointer members by `ncc_cpp_fpcall_gate` below.
  No new scratch words.

- **Static function-pointer return-type cv and pointer-to-array base matching**
  (`tools/ncc_cpp_staticfpret_gate.sh`): `pde_out_static_ptr` built
  out-of-line static function-pointer return types and pointer-to-array
  element types from the unsuffixed `W_DECLBASE`, dropping the leading
  pointer star(s) and cv already applied by `p_ptr_suffix`, so matching
  definitions such as `const int *(*S::fp)(int)` were rejected with
  `!C0048`.  The handler now saves the post-`p_ptr_suffix` base in new
  scratch `W_FPM_DEFRET` (`0xF09E3`) before parameter-list helpers can reuse
  `W_TY_TMP`, refreshes `W_DECL_CONST` from the post-suffix `W_TCONST` to
  mirror `pssfp`'s `W_FPM_BCONST` for pointer-to-array outer stars, and
  builds both function/function-pointer and pointer-to-array types from
  those saved values.  Positive covers function pointers returning
  pointer-to-const/int, nested pointer cv, const pointer fields, noexcept,
  arrays of function pointers, const element pointer arrays, member-function
  pointers, nested classes and pointer-to-array outer pointer bases with
  host clang++/g++ C++17 parity and native x86-64; 10 negatives cover
  dropped/added return const, nested pointer cv mismatch, return pointer
  depth mismatch, member-function-pointer and array return cv mismatch,
  pointer-object const mismatch in both directions and pointer-to-array
  outer base mismatch (`!C0048`), all rejected by both hosts.  Limits:
  top-level scalar return cv (`const int (*)()` versus `int (*)()`) is
  covered by `ncc_retconst_gate` below; new scratch `W_FPM_DEFRET` occupies
  `0xF09E3`.

- **Direct calls through member function pointers and callable class members**
  (`tools/ncc_cpp_fpcall_gate.sh`): `pp_qualified`'s `Class::name(...)`
  static-method path now falls back to `ppq_data` when `mt_lookup` finds no
  method or the member is non-static, leaving the static data-member lvalue
  for the postfix call dispatch (`pxf_inc_ptr`).  This covers
  `S::sfp(args)`, const static pointers, and `(S::fp)(...)` forms alongside
  the existing method path.  In `pp_call`, after `pp_bare_method` fails, the
  bare member path now tries `pp_bare_member` before file-scope lookup and
  returns the member lvalue to the postfix loop, covering bare instance/static
  function-pointer members, callable class members with `operator()`, and
  class-scope shadowing of a file-scope function name.  Positive covers
  qualified/dot/arrow/bare calls, const static pointers, two-parameter
  pointers, private friend access, nested classes, `Inner::Ops` calls,
  `(*fp)()`/`(Class::fp)()` forms, shadowing a global function, callable
  class members, retargeting updates, host clang++/g++ parity and native
  x86-64; 10 negatives cover non-function scalar calls via `Class::`, bare
  and dot forms (`!C0008`), private static/instance function-pointer access
  (`!C0058`), qualified calls to non-static or missing members (`!C0048`),
  calling a literal (`!C0008`) and calling a class member without `operator()`
  (`!C0045`), all rejected by both hosts.  Limits: indirect-call arity/type
  diagnostics beyond existing behavior and UCN/preprocessor gaps remain
  unchanged; static member-function-pointer declarator definitions are
  covered by `ncc_cpp_staticmfp_gate` below.  No new scratch words.

- **Static member-function-pointer data members with parenthesized declarators**
  (`tools/ncc_cpp_staticmfp_gate.sh`): `p_at_out_static_ptr` additionally
  recognizes `(Class[::Nested]::*` target-class chains before the defined
  `Class[::Nested]::member` name.  `pde_out_static_ptr` consumes `(`, uses
  `p_memptr_pending`/`p_memptr_parse` to capture the target class in
  `W_FPM_CLS` and sets `W_FPM_MF`, parses trailing `const`/ref/`noexcept`
  qualifiers into `W_FPM_CONST`/`W_FPM_RQ`/`W_FPM_NOEXC` and applies them to
  `TY_FUNC`, then builds `ty_mfunc` instead of `ty_ptr`.  Inner array
  dimensions reuse `W_FPM_PADD`/`W_FPM_PADN`, and the existing outer pointer
  const plus structural/pointee const checks validate the definition.
  Positive covers out-of-line scalar and array member-function pointers,
  const pointer fields, pointer-to-const-member-function types, nested target
  and defining classes, inline static initializers/arrays, bare method and
  friend access, private static member pointers, retargeting updates, host
  clang++/g++ parity and native x86-64; 10 negatives cover private access
  (`!C0058`), const pointer/array element mutation (`!C000B`), target-class,
  parameter, const-qualifier, missing-member and non-static mismatches
  (`!C0048`), and missing closing paren/trailing parameter list (`!C000A`),
  all rejected by both hosts.  Limits: overload-selected member-pointer
  initializers, pointer-to-data-member parenthesized static definitions and
  multiple/virtual-inheritance pointer-to-member adjustment remain existing
  behavior.  No new scratch words.

- **Out-of-line member `operator*` definitions**
  (`tools/ncc_cpp_outopstar_gate.sh`): `p_memptr_pending`'s lookahead scanner
  treated the token sequence `Class :: operator *` as a class-qualified
  pointer-to-member declarator (`Class::member*`), causing `p_memptr_parse`
  to look up a class member named `operator` and report `!C0017` at the
  operator token before out-of-line method parsing.  The scanner now rejects
  an identifier segment spelling `operator` (via `tok_is_str` against
  `ncc_s_operator`) and restores the lookahead, so `int M::operator*(...)`
  and nested-class out-of-line operator* definitions reach `p_opname` and
  `p_method_define`.  Positive covers out-of-line binary, const, unary,
  compound `operator*=` with assignment body, nested-class,
  pointer-returning and class-returning operator* with host clang++/g++
  parity and native x86-64; 10 negatives cover malformed class/out-of-line
  declarations, missing parameter lists/parentheses, extra tokens, missing
  RHS, malformed operator names and invalid/missing overload calls rejected
  by both hosts.  Limits: out-of-line definitions are checked against class
  declarations by `ncc_cpp_oolmethod_gate` below; compound assignment
  directly on a bare member inside a method body is covered by the
  `ncc_cpp_membercompound_gate` item below.  No new scratch words.

- **Scalar compound assignment to member/reference far-pair lvalues**
  (`tools/ncc_cpp_membercompound_gate.sh`): `p_assign`'s scalar compound path
  read the saved lvalue-state word with the direct negative offset
  `LD r1,r14,-1`; the NaN16 core zero-extends direct negative `LD`/`ST`
  immediates, so the read missed the saved `W_LVAL` slot.  Two-word far-pair
  lvalues (`W_LVAL=2`) such as implicit class members (`v += k`,
  `this->v += k`), member array elements, pointer/double member fields and
  reference-returning call results selected `I_DUP` instead of `I_DUP2` and
  trapped at runtime (`!A136E4`).  The load now uses `ADDI r3,r14,-1` plus
  `LD r1,r3,0`, selecting `I_DUP2` for all scalar compound operators (`+= -=
  *= /= %= <<= >>= &= |= ^=`).  Positive covers every operator on bare
  members, `this->` members, member array elements, double/pointer members,
  reference-returning member lvalues, direct object-field compound assignment,
  host clang++/g++ parity and native x86-64; 10 negatives cover const-method/
  const-member mutation, missing RHS or malformed operator syntax, invalid
  double modulo, rvalue LHS, class without `operator+=`, missing semicolon and
  undeclared member targets, rejected by both hosts.  Limits: invalid
  pointer/scalar compound operand conversions (`p *= 2`, `p += 1.5`,
  `v += "x"`) remain permissively checked and scalar compound-assignment
  result value category remains non-lvalue.  No new scratch words.

- **Direct negative LD/ST immediate audit in compiler/runtime frames**
  (`tools/ncc_negimm_gate.sh`): direct negative `LD`/`ST` immediates are
  zero-extended by the NaN16 core, so legacy save/restore frames using negative
  offsets addressed a far scratch area instead of their stack frames.  Fixed
  `ncc_putc`'s `npc_fd` path (positive-offset r1..r12 locals under a bumped
  r14 around `st_fd_putc`), `std_type_info_ahead`/`peek_std_type_info` result
  slots (`ADDI r3,r14,-1` + `ST/LD`), `ni_malloc_aligned` raw-pointer/magic
  header stores (`ADDI r7,r5,-1/-2` + `ST`), and `stdio.nas`
  `st_fd_write`/`st_fd_putc`/`st_fd_puts`/`st_fd_read` with proper
  positive-offset local frames and call-frame bump/restore.  The gate scan
  audits the full include closure and rejects any direct negative
  `LD`/`ST`/`LDB`/`STB`/`LDN`/`STW` immediate.  Positive covers
  printf/puts/putchar/fputs/fwrite/fprintf(stdout), file
  fopen/fputs/fputc/fgets/remove, `std::type_info` lookahead and typeid
  comparisons/name access, and malloc/free with host clang++/g++ parity and
  native x86-64; 10 negatives cover malformed typeid/type_info and qualified
  std lookahead syntax rejected by both hosts.  Limits: none beyond the audited
  include closure; `aligned_alloc` call parsing and the `ni_malloc_aligned`
  runtime path are covered by the `ncc_builtinids_gate` item below.  No new
  scratch words.

- **Unique builtin IDs (`aligned_alloc`/`dp4b` vs math classification)**
  (`tools/ncc_builtinids_gate.sh`): `B_DP4B` and `B_ALIGNED_ALLOC` collided
  with `B_ISNAN` (310) and `B_ISINF` (311); the parser's classification
  argument check range `B_ISNAN..B_FPCLASSIFY` then rejected
  `aligned_alloc(64,100)` as a one-argument float classification call, and
  runtime dispatch could route `dp4b` to `isnan`.  Renumbered `B_DP4B` to 316
  and `B_ALIGNED_ALLOC` to 317 after the 310..315 classification range; the
  gate audits all `.equ B_*` ids in `src/lib/ncc.nas` for duplicates.
  Positive covers C11 `aligned_alloc` sizes 16/32/64 alignment/writes/free/
  realloc plus math classification macros with host clang/gcc C17 parity and
  native x86-64, and runs the DP4B builtin exact-vector test; 10 negatives
  cover invalid classification arity/argument types and non-callable
  `aligned_alloc` uses rejected by both hosts.  Limits: none for this slice;
  no new scratch words.

- **Brace initialization for directly declared pointer arrays**
  (`tools/ncc_cpp_ptabrace_gate.sh`): `p_funcptr_init` recognizes an array
  type after `=` when the current token is `{`, resolves the local/global
  destination through `p_decl_store_addr`, and delegates to the existing
  `p_init_braced` aggregate initializer, which zeroes the array and initializes
  each element with `p_init_value`.  This covers arrays of pointer-to-array
  (`int (*rows[2])[3] = { &gm[0], &gm[1] }`), function-pointer arrays
  (`int (*fns[2])(int)`), member-function-pointer arrays
  (`int (C::*mps[2])()`), const element pointer-to-array arrays, empty-brace
  zero initialization and both global and local arrays.  Positive coverage
  includes all forms, host clang++/g++ parity and native x86-64; 12 negatives
  cover inner-dimension/const/function-signature/member-class mismatches,
  excess elements, missing braces/commas/braces/semicolon and unknown member
  targets with host rejection of every negative.  Limits: requires explicit
  array size and targets pointer-element arrays; no new scratch words.

- **Block-scope elaborated class tags** (`tools/ncc_cpp_elabtag_gate.sh`):
  `pss_tag_global` now distinguishes a local tag introduction (`struct P { ...`,
  `struct P;`, `struct P : Base`) from an elaborated-type-specifier use in a
  declarator (`struct P p;`, `struct P *p;`, `struct P p = { ... }`): only the
  former creates a fresh same-block SK_TYPE, while the latter first reuses a
  same-block declaration and then looks up existing outer/global tags through
  `sym_find_cur` instead of creating an empty shadow type.  `pss_tag_kind_check`
  validates that existing tags match the elaborated class-key (`struct` vs
  `union`, `!C0017`).  This restores C-style local elaborated declarations,
  designated and compound-literal initialization in C++ (also fixing the
  earlier pre-existing `ncc_cpp_new_gate` and `ncc_iso_c17_gate` failures).
  Positive covers local struct/union pointers/values, designated/compound
  initializers, parameter passing, inner-block class shadowing and restored
  outer scope after block exit, host clang++/g++ parity and native x86-64; 12
  negatives cover missing/mismatched members, invalid operators, incompatible
  tag-kind/pointer declarations, wrong dot/arrow use and unknown designated
  members rejected by both hosts.  No new scratch words.
- **C17 `math.h` classification macros** (`tools/ncc_fpclass_gate.sh`):
  `isnan`, `isinf`, `isfinite`, `isnormal`, `signbit` and `fpclassify` are
  registered as builtins with B_ISNAN..B_FPCLASSIFY ids; the builtin argument
  path enforces one argument (`!C0028`) and carries the real argument's actual
  floating type (binary64 pairs or binary32 words, no narrowing/widening) while
  rejecting integer/pointer arguments (`!C0048`).  `fp_classify_arg` reads
  `W_CALLWORDS` to pop the matching binary64 hi/lo pair or binary32 word and
  classifies NaN/infinity/zero/subnormal/normal plus sign bit; handlers return
  1/0 or `FP_*` values.  Positive covers every class for positive/negative
  double and float bit patterns (built via `memcpy`), literals, conditionals,
  enum comparisons, clang/gcc C17 parity and native x86-64; 12 negatives
  cover arity/type/syntax diagnostics rejected by both host C compilers.
  Limits: classification only; no `long double`, payload operations or math
  exception flags.
- **Predefined identifier `__func__`** (`tools/ncc_funcname_gate.sh`):
  `p_func` derives the enclosing definition's display name into nested
  frames in `NCC_FNSTK`: free functions use the identifier spelling, methods
  strip the `M<type>_` mangling prefix, constructors use the class tag (e.g.
  `C`), and destructors prepend `~` (e.g. `~C`); local-class method replay
  stacks inner frames inside enclosing function frames.  `pp_ident` lowers
  `__func__` to a static lvalue of type `const char[N]` (`N = strlen(name)+1`)
  whose NUL-terminated bytes are materialized lazily in `C_RODATA` and shared
  by all occurrences in one function, while `p_sizeof_name` returns `N` for
  `sizeof(__func__)` and `sizeof __func__`.  `per_array` decay now produces
  pointer-to-const for const array lvalues, and subscript lvalues preserve
  pointer-to-const constness across arbitrary index expressions, so
  `__func__` decays to `const char*`, works in pointer arithmetic/comparison
  and argument passing, and rejects assignment, subscript/deref mutation,
  increment and const-dropping initialization with `!C000B`; use outside a
  function body reports `!C0006`.  Positive coverage includes free functions,
  overloads, in-class/out-of-line/static/const methods, in-class and
  out-of-line constructors/destructors, local-class methods, both `sizeof`
  spellings, decay/subscript/pointer operations, host clang++/g++ parity and
  native x86-64.  Negatives cover `!C0006` file-scope use (including
  `sizeof`) and `!C000B` assignment/indexing/variable-index/method/deref/
  increment/const-drop cases.  Limits at that slice: operator and conversion-
  operator definitions used internal synthetic names (now covered by the
  `ncc_cpp_opfnname_gate` item above), and user declarations named `__func__`
  are covered by `ncc_funcname_decl_gate` below.  New
  kdata scratch `W_FN_DEPTH`, `W_FN_TMP`, `W_FN_LEN`, `W_FN_SRC` lives at
  `0xF0964`..`0xF0967`; name frames live in `NCC_FNSTK` at `2320000`.

- **Reserved `__func__` declaration-name diagnostics**
  (`tools/ncc_funcname_decl_gate.sh`): `reject_func_decl_name` rejects the
  predefined identifier spelling `__func__` when it appears as a user
  declaration name (current `K_IDENT` token matches via `tok_is_str`) and
  reports `!C0017`.  `sym_get_cur`/`sym_new_cur` invoke the check before
  symbol creation, covering global/local variables, free function
  declarations/definitions, parameters, struct/class fields, aliases, tags,
  enumerators and labels; `pss_method_try` and `p_method_define` invoke it
  before method mangling so in-class and out-of-line method names are
  rejected as well.  Valid `__func__` expressions remain unchanged (free
  functions, static/instance methods, subscript/sizeof and identifiers merely
  containing the substring).  Positive covers those valid forms with host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover global/local
  variables, free function definition, parameter, field, in-class and
  out-of-line methods, typedef alias, enumerator and label/goto names
  (`!C0017`), rejected by both hosts.  Limits: non-declaration member-access
  spellings retain existing behavior; no new scratch words.

- **C++17 `noexcept(expression)` operator**
  (`tools/ncc_cpp_noexceptop_gate.sh`): `pp_ident` recognizes the identifier
  `noexcept` followed by `(` and dispatches to `p_noexcept_op`, which parses
  the unevaluated operand with `p_expr`, restores `W_IRPC`/`W_LOCALB` to
  discard its emitted code, and pushes the compile-time boolean result (`1`
  when the operand cannot throw, `0` otherwise).  During the operand parse,
  `W_NX_TRACK`/`W_NX_THROW` (`0xF0C7A`..`0xF0C7B`) record potentially
  throwing operations: `ir_emit` inspects direct `I_CALL` operands by symbol
  index and checks the noexcept bit in `SY_USED` (covering free functions,
  overload-selected functions, methods, constructors and conversion calls),
  `pp_call_fp_is` and `pxf_call_after_setup` check the callee type through
  `nx_note_callee_type` for function pointers and member-function pointers
  (unwrapping pointer/reference layers and `TY_MFUNC` to `TY_FUNC`), virtual
  method/operator/destructor `I_VCALL` sites check their selected symbol
  through `nx_note_sym`, and `dynamic_cast<T&>` marks throwing while
  `dynamic_cast<T*>` remains non-throwing.  Nested `noexcept(...)` operators
  save and restore the outer tracking/throw state so the inner operator is
  itself a non-throwing constant expression; builtins are treated as
  potentially throwing unless their symbol carries the noexcept bit.  Positive
  coverage includes literals and arithmetic, free/overloaded/member/static/
  out-of-line calls, `noexcept(true/false/expr)` callees, function and
  member-function pointers (including `(*fp)()`), conversion operators,
  virtual dispatch, nested `noexcept`, `sizeof`/cast operands,
  `dynamic_cast` pointer/reference, `static_assert` use and host clang++/g++
  parity; 12 negatives cover malformed/missing-paren operands, undeclared
  names/members, wrong-operator syntax, pointer noexcept mismatch, invalid
  lvalue/assignment uses and a failed one-argument
  `static_assert(noexcept(f()))` with host clang++/g++ rejection of every
  negative, plus native x86-64.  Limits at that slice: `new`/`delete`
  allocation/failure exceptions, implicit destructor exception specifications,
  `typeid` polymorphic null throws and `throw` expressions were not modelled;
  the operand is parsed for call/type effects only (no runtime evaluation).
  The next `ncc_cpp_noexceptop2_gate` item covers new/delete/typeid; implicit
  destructor specs and `throw` expressions remain unmodelled.

- **`noexcept` completeness for new, delete and typeid**
  (`tools/ncc_cpp_noexceptop2_gate.sh`): non-placement `new`/`new[]`
  expressions mark the noexcept operand potentially throwing in `pu_new`
  (placement new remains non-throwing unless its constructor calls throw);
  `delete`/`delete[]` are now parseable as expressions via `p_delete_expr`
  shared with the statement parser, and the internal `free()` call suppresses
  noexcept tracking only around its own I_CALL while destructor calls still
  check their symbol noexcept bit; `typeid` on a polymorphic glvalue marks
  throwing while type/non-polymorphic operands stay non-throwing.  Built-in
  empty headers `<new>` and `<typeinfo>` are accepted by the include resolver
  so standard C++ test sources including them compile.  Positive covers
  new/new[]/placement new, delete with trivial/noexcept/noexcept(false)
  destructors, and typeid on type/non-polymorphic/pointer/polymorphic-glvalue
  operands with host clang++/g++ parity and native x86-64; 12 negatives cover
  malformed new/delete/typeid and undeclared/invalid operands rejected by both
  hosts.  Limits: implicit member/base destructor exception propagation and `throw`
  expressions remain unmodelled (user-defined destructor default noexcept is
  covered by the next `ncc_cpp_dtornoexcept_gate` item); allocation failure
  paths are not executed.

- **Implicit `noexcept` on destructors** (`tools/ncc_cpp_dtornoexcept_gate.sh`):
  `p_func` initializes `W_M_NOEXC` to 1 when `W_DEFKIND==2` (destructor
  definition/declaration), so destructors without an explicit noexcept
  specification are noexcept(true) per C++, while constructors, methods and
  free functions keep the default potentially-throwing flag; explicit
  `noexcept(true/false)`/`noexcept(expr)` specifications still override the
  default through `pfu_spec_noexc`.  Positive covers in-class/out-of-line/
  virtual/derived default destructors, explicit `noexcept(true/false)` and
  constant-expression destructor specs, delete expressions and ordinary
  potentially-throwing method calls, host clang++/g++ parity and native
  x86-64; 8 negatives cover malformed/nonconstant destructor noexcept specs
  and invalid destructor declarations rejected by both hosts.  Limits:
  implicit destructor synthesis from member/base destructors and `throw`
  expressions remain unmodelled; no new scratch words.

- **Conversion-constructor acceptance and ambiguous-overload diagnostics**
  (`tools/ncc_cpp_ambig_gate.sh`): class-target parameters accept implicit
  one-argument conversion constructors with a constant user-conversion rank
  (20) in `ty_match_score`, so standard scalar conversions (40/50/100) and
  exact class matches outrank them while distinct conversion constructors are
  indistinguishable.  Free-function, method and constructor overload lookup
  check tied best-score candidates via `sym_same_sig` (parameter count/types
  and ref-qualifier); distinct tied signatures report `!C0061`, while
  prototype/definition duplicates of one signature still resolve to the
  defined entry.  Limits: ambiguous multiple conversion-operator candidates in
  implicit conversion selection and remaining operator-overload forms remain.

- **Temporary destructor cleanup** (`tools/ncc_cpp_tempdtor_gate.sh`):
  conversion-constructor and functional-cast temporaries whose class has a
  user destructor are registered in `NCC_TEMPS` and destroyed newest-first at
  statement, declaration, `if`/`while`/`do`/`for`/`switch` condition,
  `for` init/post, block-end and return-statement full-expression boundaries;
  temporaries from comma expressions live to the enclosing statement end.
  Each temporary carries a zero-initialised global runtime guard word that is
  set after construction, tested before destruction, and cleared afterwards,
  so conditionally executed temporaries in `?:` and short-circuit `&&`/`||`
  are destroyed only when actually constructed.  Temporaries whose class has
  no user destructor destroy class-typed members, arrays and base subobjects
  through the existing implicit-destructor traversal using a temporary
  pointer override.  File-scope initializer temporaries register and flush
  through the same cleanup path at the end of their file-scope declaration,
  so their destructors execute during global initialization.  Temporaries
  returned by struct-returning calls and class conversion operators with an
  explicit user destructor are captured in runtime pointer slots (mode 2/3
  entries) and destroyed via the same guarded cleanup, including implicit
  member/base destructor traversal via pointer-slot this overrides.  Limits:
  recursive invocations sharing the same temporary site guard remain.

- **Rvalue references and move special members**
  (`tools/ncc_cpp_move_gate.sh`): `T&&` declarators create a distinct
  flagged reference type; `static_cast<T&&>(lvalue)` and C-style
  `(T&&)lvalue` produce xvalue reference expressions, while named
  rvalue-reference variables remain lvalues.  Class copy-initialization and
  direct constructor calls choose move constructors for rvalue-ref arguments
  versus copy constructors for same-class lvalues; overloaded `operator=`
  selection trial-parses the RHS type to choose copy versus move assignment
  (including chained assignment), and implicit aggregate assignment handles
  rvalue-ref values.  A contextual `std::move(x)` intrinsic (recognized
  without general namespace/header support) produces an xvalue reference via
  the reference-cast path, and rvalue-reference returns (`T&& f(T&&)` /
  `return static_cast<T&&>(x)`) preserve the xvalue reference type across
  calls so move construction/assignment/arguments select correctly.  A
  contextual `std::forward<T>(x)` intrinsic applies reference collapsing
  (`T` -> `T&&`, `T&` -> `T&`, `T&&` -> `T&&`) to expose lvalue/xvalue
  references for forwarding functions.  A contextual
  reference-qualified member declaration/definition (`Ret f() &` / `&&`,
  `tools/ncc_cpp_refqual_gate.sh`) records the receiver qualifier on the
  method symbol, and typed method overload resolution filters lvalue- versus
  rvalue-qualified overloads by the receiver expression value category
  (`std::move`/`static_cast<T&&>`/rvalue-reference returns are rvalues; named
  rvalue-reference variables are lvalues), rejecting mismatched receiver
  calls with `!C005E`; named-cast results also support postfix member calls.
  Class prvalue value-category tracking (`tools/ncc_cpp_prvalue_gate.sh`)
  marks by-value class returns and functional-cast temporaries (`C(args)`)
  as rvalues, propagates rvalue category to members (xvalues) while keeping
  arrow/deref/subscript/named rvalue-reference expressions lvalues, and uses
  that category for ref-qualified overload selection.  Scalar/typedef
  functional casts (`tools/ncc_cpp_fcast_gate.sh`) parse builtin type names
  (`int(x)`, `double(x)`, `unsigned long(x)`) and typedef scalar/pointer
  names with parenthesized operands, support nested casts and empty parens
  value-initialization, and reuse the scalar cast path.  Limits: general
  `<utility>`/namespace support, finer scalar conversion sub-ranks,
  constructed-operator ambiguity and remaining operator-overload forms remain.

- **Class-returning functions and return/default-init conversions**
  (`tools/ncc_cpp_convret_gate.sh`): file-scope class-returning
  declarations/definitions are distinguished from constructed global objects
  by parameter-list lookahead, and return statements return class values
  through `I_RETSTRUCT` copies, applying conversion constructors when a
  non-class expression is returned from a class-returning free function or
  method.  Class-typed default member initializers such as `U u = 4;` use
  conversion constructors in explicit and implicit constructors (including
  globals) while rejecting explicit constructors with `!C005D`; returned
  rvalues support member calls.  Limits: user-defined copy-constructor
  elision semantics on returned class objects and returning unions remain.

- **Reference `dynamic_cast`** (`tools/ncc_cpp_dyncast2_gate.sh`):
  `dynamic_cast<T&>(e)` on polymorphic class lvalues (reference variables,
  object lvalues and dereferenced polymorphic pointers) performs the same
  vtable-id/parent-chain hierarchy check as pointer `dynamic_cast`, returning
  a target-class lvalue reference pair for valid up/down casts and rejecting
  inaccessible static upcasts with `!C0058`.  In the no-exception build a
  failed reference cast aborts at runtime with `!C0060` instead of throwing
  `std::bad_cast`.  Limits: sibling cross-casts and casts involving multiple
  polymorphic bases remain.

- **Runtime type identification (`typeid`)** (`tools/ncc_cpp_typeid_gate.sh`):
  contextual `typeid(Type)` and `typeid(expr)` expressions produce an
  internal comparable integer type token used with `==`/`!=` (and storable in
  integer variables).  `typeid(Type)` and non-polymorphic expressions yield
  the static type token, with the operand IR rewound so the operand is not
  evaluated (side effects do not run); polymorphic class glvalues (objects,
  pointer dereferences, references, member subobjects) are evaluated and load
  the dynamic class type id from the object's vtable id via `I_TYPEID`,
  including non-zero-vptr derived objects and primary-polymorphic-base
  multiple inheritance.  Typeid results materialize as `std::type_info`
  lvalues (see next item).  Limits: no `std::bad_typeid` throw for null
  polymorphic dereferences, and array/function operand type preservation and
  rvalue class temporaries are not covered yet.

- **`std::type_info` API** (`tools/ncc_cpp_typeinfo2_gate.sh`): contextual
  `std::type_info` type names are recognized by `p_typespec`/`p_is_type` and
  `peek_std_type_info` lookahead (including casts and `sizeof`) and mapped to
  built-in type id `T_TYPEINFO` (a 4-byte integer token).  `typeid` results
  materialize into frame temporaries inside functions so `const
  std::type_info&` bindings and by-value copies work.  `.name()` returns
  `const char*` into compile-time generated strings: `tinfo_build_table`
  populates `C_TINFO[type_id]` with simple names for builtin types (`int`,
  `double`, ...), class/union/enum tag symbols from the symbol table, and an
  `<unnamed>` fallback; the method loads the pointer for the runtime type-id
  token.  `.before()` compares type-id tokens numerically, `.hash_code()`
  returns the token as `unsigned int`, and equality/inequality use the builtin
  integer token compare.  Limits: names are simple names rather than GCC
  mangled ABI names; composite/pointer/reference/array type names fall back to
  `<unnamed>`; `type_info` remains copyable token storage and has no deleted
  copy constructor; `before()` ordering is implementation-defined token order
  and there is no `std::bad_typeid` exception path.

- **Top-level return-type cv on function and function-pointer types**
  (`tools/ncc_retconst_gate.sh`): TY_FUNC `TY_SIGN` bit 5 (`32`) records
  top-level const on a function return type via `ty_func_is_retconst`/
  `ty_func_set_retconst`, and `ty_func_same` compares it so function-pointer,
  member-function-pointer and static member type matching reject return-const
  mismatches.  `p_func` captures the return flag into `W_FUN_RETCONST`
  (`0xF09E4`, except constructors/destructors), stamps the function/method
  symbol `SY_USED` bit `0x00080000`, and `ty_func_from_sym`/
  `ty_func_from_method` propagate it; deferred method/conversion records save
  the flag in word 158 for replay and friend records save/restore
  `W_FR_RETCONST` (`0xF09E9`).  `p_funcptr_decl` (`W_FP_RETCONST`,
  `0xF09E5`), `p_funcptr_type` (`W_FPT_RETCONST`, `0xF09E6`, saved around
  recursive parameter-list parsing), `p_func_type_from_params`
  (`W_FT_RETCONST`, `0xF09E7`), `pssfp` (`W_FPM_BCONST`, cleared when nested
  PTA consumes base const) and `pde_out_static_ptr` (`W_FPM_DEFCONST`,
  `0xF09E8`) stamp return const on constructed function types.  Member-
  function-pointer conversions in `ptr_const_check` now compare complete
  function signatures through `ty_func_same` with the noexcept-removal
  allowance via `ty_func_noexc_rel`.  Positive covers const/non-const scalar
  and noexcept returns, typedef/using function aliases, static member
  function pointers and out-of-line definitions, struct function-pointer
  fields, const member-function pointers, inline/out-of-line/friend/static
  methods and conversion operators with host clang++/g++ C++17 parity and
  native x86-64; 10 negatives cover function-pointer initialization,
  assignment, call-argument and pointer-variable mismatches, static member
  out-of-line definition mismatches, function typedef mismatch and member-
  function-pointer signature mismatches (`!C0048`/`!C000B`), rejected by
  both hosts.  Limits: declaration/definition conflicts differing only in
  top-level return cv are covered by `ncc_retconst_conflict_gate` below;
  local pointer-return top-level const declarator syntax is covered by
  `ncc_local_fpret_gate` below; top-level volatile return qualification on
  function/member declarations is covered by `ncc_cpp_volret_gate` below;
  volatile return cv inside function/member-pointer types, typedef/using
  aliases, struct fields and static function-pointer definitions is covered
  by `ncc_cpp_volptr_gate` below, while volatile pointee/pointer-to-array
  element/reference qualification and object volatile enforcement remain open;
  new scratch words
  `W_FUN_RETCONST`/`W_FP_RETCONST`/`W_FPT_RETCONST`/`W_FT_RETCONST`/
  `W_FPM_DEFCONST`/`W_FR_RETCONST` occupy `0xF09E4`..`0xF09E9`.

- **Local function-pointer/pointer-to-array declarators with pointer-suffixed
  base types** (`tools/ncc_local_fpret_gate.sh`): `p_decl`'s per-declarator
  path now resets `W_TCONST` from `W_DECL_CONST` and applies `p_ptr_suffix`
  to `W_TY_RET` before `p_at_funcptr_decl`/`p_funcptr_decl`, instead of only
  recognizing parenthesized declarators at the unprefixed base.  Local
  declarations such as `int *(*p)(int)`, `const int *(*p)(int)`,
  `int *const (*p)()`, `int (*pa)[2]` and `int *(*pb)[2]` now build the full
  return/element pointer type and pass it to `p_funcptr_decl`; local
  function-pointer typedefs with pointer returns and comma-separated ordinary
  pointer declarators (including const base elements) use the same path.
  Positive covers non-const/const pointer returns, top-level const pointer
  returns, pointer-to-array and pointer-to-array-of-pointer locals, local
  typedef function pointers and const-base comma declarators with host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover pointer-
  return const add/drop, top-level const pointer return mismatch, parameter
  mismatch, local PTA element/dimension mismatches, const-base comma pointer
  mutation and local typedef function pointer mismatch (`!C0048`/`!C000B`),
  rejected by both hosts.  Limits: comma-separated lists of parenthesized
  function-pointer/PTA declarators are covered by
  `ncc_local_fpcomma_gate` below; no new scratch words.

- **Conflicting return-const declarations and definitions**
  (`tools/ncc_retconst_conflict_gate.sh`): `func_retconst_conflict_check`
  scans earlier `SK_FUNC` symbols with the exact name, parameter signature,
  ref-qualifier and member-const signature via `sym_same_sig`; when the
  `SY_USED` return-const bit differs it reports `!C0061`.  The check runs
  after each `p_func` signature registration before prototype/body
  completion, covering free-function declarations/definitions, repeated
  declarations, out-of-line method definitions and conversion-operator
  definitions.  Positive keeps matching prototype/definition pairs,
  repeated identical declarations, overloads with different parameter or
  const-method signatures, matching const/non-const member overloads,
  top-level const pointer returns and matching conversion operators with
  host clang++/g++ C++17 parity and native x86-64; 10 negatives cover
  free-function mismatches in both directions, conflicting repeated
  declarations and definitions, top-level const pointer return mismatch,
  member-function return-const mismatch both ways and conversion-operator
  target-const mismatch both ways (`!C0061`), rejected by both hosts.
  Limits: other return-type conflicts such as scalar/pointer differences are
  covered by `ncc_rettype_conflict_gate` below; no new scratch words.

- **C escape decoding in `#line` filename string literals**
  (`tools/ncc_lineesc_gate.sh`): the `#line` filename decoder now decodes C
  simple escapes (`\a`, `\b`, `\f`, `\n`, `\r`, `\t`, `\v`, `\?`,
  `\'`, `\"`, `\\`), octal escapes (one to three digits, value capped at
  255) and hex escapes (`\x` plus one or more hex digits, value capped at
  255); invalid or out-of-range hex/octal escapes report `!C0063`.  Decoded
  CR (`0x0d`) normalizes to LF (`0x0a`) matching both host preprocessors;
  embedded NUL stops filename accumulation while the rest of the literal is
  still scanned, and unknown escapes retain the escaped character for host
  compatibility.  New scratch words `W_LINE_ESC` (`0xF09EA`),
  `W_LINE_ACC` (`0xF09EB`), `W_LINE_STOP` (`0xF09EC`) and `W_LINE_CNT`
  (`0xF09ED`) hold the current escape/digit state.  Positive dumps
  `__FILE__` bytes via `sizeof` and unsigned char indexing across all simple
  escapes, octal/hex forms, escaped CR normalization, embedded NUL truncation
  and an unknown escape with host clang++/g++ C++17 parity and native
  x86-64; 10 negatives cover missing/invalid hex digits, hex values above
  255 (including long leading-zero digits and trailing hex letters) and
  octal values above 255 (`!C0063`), rejected by both hosts.  Limits:
  universal character name escapes (`\u`/`\U`) in `#line` filenames are
  covered by `ncc_lineucn_gate` below.

- **Const string-literal lvalues and allowed decays**
  (`tools/ncc_strlit_const_gate.sh`): `pp_string` now gives string literals
  the special literal-const pointer type via `ty_ptr_lit_const` (TY_PTR sign
  bit 2 const + bit 4 literal), so subscript/deref and pointer arithmetic
  preserve const-element status across narrow, `u8`, `u`, `U` and `L`
  literals.  Direct mutation of literal elements (assignment, prefix/postfix
  increment, compound assignment, including through `+N` arithmetic)
  reports `!C000B`.  `ptr_const_check` permits dropping literal-const only
  (preserving host `char *p = "abc"` and literal-to-`char*` argument
  compatibility), and `ty_litptr_norm` normalizes literal pointers to const
  pointers during `ty_match_score` so overload resolution ranks `const
  char*` exact above deprecated `char*` conversion.  Positive covers
  direct literal reads, `sizeof`, pointer arithmetic, all string encodings,
  mutable char-array initialization/writes, `char*` literal declarations,
  const-char reads, passing literals to `char*`/`const char*` functions and
  const-vs-char overload selection with host clang++/g++ C++17 parity and
  native x86-64; 10 negatives cover literal subscript/deref assignment,
  postfix/prefix increment, compound assignment, pointer-arithmetic
  subscript/deref assignment and wide/u8/u16 literal mutations (`!C000B`),
  rejected by both hosts.  Limits: C-mode literal mutation follows the same
  C++ const-literal rule; storing a literal in `char*` intentionally drops
  the literal-only metadata; no new scratch words.

- **Universal character name escapes in `#line` filenames**
  (`tools/ncc_lineucn_gate.sh`): the `#line` filename decoder recognizes
  `\uXXXX` and `\UXXXXXXXX` UCN escapes by reusing `lex_ucn_digits`,
  `lex_ucn_validate` and `lex_ucn_store`: exactly 4/8 hex digits are consumed,
  incomplete/non-hex sequences, surrogates and values above `0x10FFFF` report
  `!C0064`, and valid non-surrogate codepoints (including C++-accepted basic
  and control codepoints) are encoded as UTF-8 bytes and appended with the
  filename's CR-to-LF and embedded-NUL truncation rules.  Positive dumps
  `__FILE__` bytes across 2/3/4-byte UTF-8, BMP/non-BMP, basic/control
  codepoints, embedded NUL truncation, CR normalization and both `\u`/`\U`
  forms with host clang++/g++ C++17 parity and native x86-64; 10 negatives
  cover incomplete 4/8-digit sequences, non-hex digits, surrogate codepoints
  in both forms and out-of-range values (`!C0064`), rejected by both hosts.
  Limits: no new scratch words.

- **Pointer-to-array return base element const**
  (`tools/ncc_cpp_ptaretconst_gate.sh`): `p_func`'s `W_PTA_PENDING` hook
  now wraps the assembled array return type with `ty_ptr_const` when
  `W_FUN_RETCONST` captured a const base element (`const T (*f())[N]`), then
  clears `W_FUN_RETCONST` so the pointer-to-array return does not stamp
  top-level return-const metadata; non-const PTA returns still use `ty_ptr`.
  The new `ty_pta_ptr_sig` helper classifies return types as non-PTA,
  non-const-PTA or const-PTA, and `func_retconst_conflict_check` compares
  this key when both declarations are PTA returns, reporting `!C0061` on
  pointee-const mismatches.  Positive covers free functions and
  inline/out-of-line, const, static and nested-class member PTA const
  returns, const/non-const pointer assignments, non-const PTA mutation,
  non-const-to-const return conversion, indexing/deref/sizeof, PTA-parameter
  overload selection and member overloads with different PTA returns with
  host clang++/g++ C++17 parity and native x86-64; 10 negatives cover
  inline/deref/static/free const PTA mutation, const-drop assignment,
  const-dropping return, member/static declaration-definition PTA
  pointee-const conflicts in both directions and local const PTA pointer
  mutation (`!C000B`/`!C0061`), rejected by both hosts.  Limits:
  free-function PTA declaration conflicts parsed through
  `p_funcptr_decl`/`pfpd_outer` are covered by
  `ncc_outer_retconflict_gate` below; deeper element-type cv mismatches
  inside PTA element types remain unchecked; no new scratch words.

- **Comma-separated local parenthesized declarators**
  (`tools/ncc_local_fpcomma_gate.sh`): `p_decl`'s parenthesized-declarator
  path now continues the declaration list on `,` back through `pd_one`
  instead of requiring an immediate `;`, so function-pointer,
  member-function-pointer, pointer-to-array and ordinary declarators can be
  interleaved in any order.  New scratch `W_DECL_SCLASS` (`0xF09EE`) saves
  the declaration storage class after `p_typespec`; `pd_one` restores it
  each iteration because parameter-list `p_typespec` calls clear `W_SCLASS`
  (this preserves typedef mode for later local declarators such as mixed
  local typedef comma lists).  Positive covers uninitialized/initialized
  pairs, mixed function-pointer + scalar + PTA + pointer chains, const-base
  PTA pairs, local typedef comma lists including mixed typedef/scalar,
  function-pointer arrays, member-function-pointer pairs, and
  calls/indexing with host clang++/g++ C++17 parity and native x86-64;
  10 negatives cover second-declarator function/PTA/member-pointer/typedef
  mismatches, const-base PTA mutation on the second declarator, unnamed
  second parenthesized declarator, mixed const-drop pointer,
  post-declaration assignment mismatch and trailing comma
  (`!C0048`/`!C000B`/`!C0017`), rejected by both hosts.  Limits:
  static local function-pointer/PTA storage is covered by
  `ncc_staticlocal_fp_gate` below; file-scope `p_decl_external` comma lists
  are covered by `ncc_global_fpcomma_gate` below; nested direct
  function-pointer PTA comma lists remain uncovered; new scratch
  `W_DECL_SCLASS` at `0xF09EE`.

- **File-scope comma-separated parenthesized and mixed declarators**
  (`tools/ncc_global_fpcomma_gate.sh`): `p_decl_external` now saves
  `W_DECL_SCLASS`/`W_DECL_CONST`; initial and comma-separated parenthesized
  declarators share `pde_funcptr_decl`, which consumes `,` and returns to
  `pde_one_more`.  `pde_one_more` restores storage class/base element const,
  re-applies `p_ptr_suffix` to `W_DECLBASE`, and dispatches parenthesized
  declarators to `pde_funcptr_decl`, typedefs via `pde_typedef_from_tmp`/
  `pde_typedef_have` from the pointer-suffixed `W_TY_TMP`, and ordinary
  declarators through `pde_one`; `pde_typedef_more` reuses the dispatcher so
  typedef lists can mix ordinary/parenthesized declarators in either order.
  Positive covers global function-pointer pairs
  (initialized/uninitialized), PTA and const-base PTA pairs, const/pointer
  return function pointers, fully mixed function-pointer/scalar/PTA/pointer
  chains, typedef comma lists, function-pointer arrays and member-pointer
  pairs with host clang++/g++ C++17 parity and native x86-64; 10 negatives
  cover second-declarator function/PTA/member-pointer/typedef mismatches,
  const-base PTA mutation, trailing comma, PTA decay mismatch, mixed
  const-drop pointer, assignment mismatch and missing semicolon
  (`!C0048`/`!C000B`/`!C0017`/`!C0018`), rejected by both hosts.  Limits:
  nested direct function-pointer PTA comma lists remain uncovered; static
  local function-pointer/PTA storage is covered by
  `ncc_staticlocal_fp_gate` below; no new scratch words (reuses
  `W_DECL_SCLASS` at `0xF09EE`).

- **Conflicting function return types beyond return `const`**
  (`tools/ncc_rettype_conflict_gate.sh`): new `ty_exact_same` recursively
  compares exact return types including pointer/reference cv signs, array
  bounds, member-pointer class/member types, member-function signatures and
  function signatures, while canonical scalar/struct/enum type ids compare
  directly.  `func_retconst_conflict_check` now falls through from its
  top-level return-const and PTA-pointee-const checks to `ty_exact_same` and
  reports `!C0061` when matching name/parameter signatures have differing
  return types.  Positive keeps matching typedef/struct/pointer-const
  prototype-definition pairs and overloads with differing parameter and
  return types (free and member) working with host clang++/g++ C++17 parity
  and native x86-64; 10 negatives cover free scalar mismatches, repeated
  conflicting declarations, pointer pointee-const/base and
  pointer-vs-scalar mismatches, member declaration-definition mismatches in
  both directions, static member mismatch and member PTA return dimension
  mismatch (`!C0061`), rejected by both hosts.  Limits: enum types remain
  modeled as `int` for return-type identity; out-of-line conversion-operator
  definitions to undeclared target types are covered by
  `ncc_cpp_oolmethod_gate` below and free-function PTA conflicts on the
  `pfpd_outer` path are covered by `ncc_outer_retconflict_gate` below; no new
  scratch words.

- **Static local function-pointer/PTA storage and guarded initialization**
  (`tools/ncc_staticlocal_fp_gate.sh`): `p_decl` passes mode 5 to
  `p_funcptr_decl` for parenthesized declarators with local `static`
  storage; `p_funcptr_decl` treats mode 5 as local symbol creation
  (`SK_LOCAL`) with static storage (`SY_CLS=1`) and allocates the object in
  the global byte area through the global allocation path, preserving
  const-object marking for `int (* const p)(int)` and const-base PTA types.
  `p_funcptr_init` allocates a zeroed one-shot guard for mode-5 initialized
  declarators, emits `JNZ` over the initializer/store, writes the guard flag
  after initialization and patches the branch; array, reference and scalar
  address paths treat modes 0/4 as local and modes 1/5 as global.  Positive
  covers initialized, uninitialized, PTA, array, member-pointer, comma-pair
  and const/const-object static locals plus parameter-dependent/dynamic
  initializers evaluated once with persistence across calls, host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover static
  const function/member-pointer reassignment, const-base/const-pointer PTA
  mutation and reassignment, mismatched function/PTA/member-pointer
  initializers and comma second-initializer mismatch
  (`!C000B`/`!C0048`), rejected by both hosts.  Limits: guards are simple
  non-thread-safe flags; ordinary scalar/class local-static initialization
  is covered by `ncc_staticlocal_init_gate` below; no new scratch words.

- **Guarded initialization for ordinary static local objects**
  (`tools/ncc_staticlocal_init_gate.sh`): new `static_init_guard_begin`/
  `static_init_guard_end` helpers allocate a zeroed one-shot guard when
  `W_FUNCSYM != 0` and `W_DECL_SCLASS == 1` (using the saved declaration
  storage class so initializer parsing cannot clear it), emit `JNZ` over the
  initialization code, then mark the guard complete and patch the branch;
  new scratch `W_SLG_GUARD`/`W_SLG_L1` occupy `0xF09EF`..`0xF09F0`.
  `p_decl` wraps string-array initialization (also passing the global address
  flag for static char arrays), array brace initialization, direct-brace
  aggregate/scalar initialization, scalar/conversion/copy-constructor
  initialization and struct aggregate initialization.  Static references
  retain `p_ref_init_value`'s own guard, automatic locals remain unguarded
  and existing class constructor/brace guards are unchanged.  Positive
  covers static int/pointer/array/string/aggregate/direct-brace/copy-class/
  conversion-class/persisted values, parameter-independent dynamic
  initializer side effects evaluated once, and automatic-local re-evaluation
  with host clang++/g++ C++17 parity and native x86-64; 10 negatives cover
  const scalar/array/string/struct-field mutation, const-pointer object
  reassignment, const-drop initialization and brace/aggregate excess-
  initializer diagnostics (`!C000B`/`!C0023`), rejected by both hosts.
  Limits: guards are simple non-thread-safe flags; malformed scalar string/
  integer conversion diagnostics remain pre-existing; new scratch
  `W_SLG_GUARD`/`W_SLG_L1` at `0xF09EF`..`0xF09F0`.

- **Conflicting free function returns on the `pfpd_outer` path**
  (`tools/ncc_outer_retconflict_gate.sh`): `pfpd_outer_final` now populates
  the new `SK_FUNC` symbol's `SY_KIND`/`SY_TYPE`/`SY_NP`/`SY_ARG` fields
  before calling `func_retconst_conflict_check`, so free functions returning
  pointer-to-array or pointer-to-function diagnose conflicting return types
  against earlier same-name/same-parameter symbols through the existing
  return-const, PTA-pointee-const and exact-type checks (`!C0061`).
  Positive covers matching repeated free PTA declarations/definitions,
  const-base PTA returns and function-pointer returns with host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover PTA
  dimension, const-base and inner-pointer-const mismatches in both
  directions, repeated conflicting declarations, function-pointer
  scalar-return and parameter mismatches, cross normal/outer return-type
  conflicts both ways and parameterized PTA return mismatch (`!C0061`),
  rejected by both hosts.  Limits: no new scratch words.

- **Multi-layer pointer qualifiers in nested direct PTA declarators**
  (`tools/ncc_cpp_nestedptamulti_gate.sh`): `p_funcptr_decl`'s NPTA inner
  grouping now parses one or more pointer stars with per-layer qualifiers via
  `p_fp_ptr_quals`; it resets `W_FP_DECMASK`/`W_FP_DECBIT` for the inner
  grouping, records each wrapped layer's const qualifier in `W_FP_DECMASK`,
  increments `W_FP_STARS` for extra inner pointer layers, and keeps the last
  star's flag in `W_FP_OBJ_CONST`.  Existing `pfpd_wrap` then constructs the
  pointer-to-const-pointer/function chain with `ty_ptr`/`ty_ptr_const` and
  symbol const marking.  Positive covers global/local/static/typedef named
  declarations, pointer-to-const-pointer-to-function,
  pointer-to-pointer-to-function, const top-level object layers, null
  initialization, reassignment, double/triple dereference calls, `sizeof`
  and function return values with host clang++/g++ C++17 parity and native
  x86-64; 10 negatives cover const pointee/top-object reassignment, wrong
  pointer-depth initialization, const-drop initialization, calling through a
  pointer-to-pointer without dereference, return-dimension mismatch, deeper
  layer mutation, triple-to-double assignment, double-star wrong init and
  unnamed multi-star declarator (`!C000B`/`!C0048`/`!C0008`/`!C0017`),
  rejected by both hosts.  Limits: multi-star abstract/cast type-ids
  (`p_funcptr_type`) are covered by `ncc_cpp_nestedptamultitype_gate` below;
  struct-field (`pssfp`) multi-star nested forms are covered by
  `ncc_cpp_ptafieldmulti_gate` below; no new scratch words.

- **Multi-layer pointer qualifiers in abstract/cast nested PTA type-ids**
  (`tools/ncc_cpp_nestedptamultitype_gate.sh`): `p_funcptr_type`'s
  `pfat_nested` inner grouping now resets `W_FP_TCMASK`/`W_FP_TCBIT` and
  parses one or more inner pointer stars with per-layer qualifiers via
  `p_fp_ptr_quals`, recording each layer's const bit in `W_FP_TCMASK` and
  incrementing the stack star count (`-4`) for extra inner layers before the
  optional inner name.  Existing `pfat_wrap` constructs the
  pointer-to-const-pointer/function chain and `pfat_ref_done` propagates the
  top-layer const flag to `W_TCONST` for aliases/casts.  Positive covers
  `using` aliases with pointer-to-const-pointer and const-top layers,
  pointer-to-pointer-to-function casts, `static_cast` to abstract multi-star
  type-ids, double-dereference calls, `sizeof` and function return values
  with host clang++/g++ C++17 parity and native x86-64; 10 negatives cover
  const top-object/pointer-layer reassignment, const-drop initialization and
  casts, wrong nested alias initialization, calling through
  pointer-to-pointer without dereference, wrong return-dimension alias and
  const alias reassignment (`!C000B`/`!C0048`/`!C0008`), rejected by both
  hosts.  Limits: struct-field (`pssfp`) multi-star forms are covered by
  `ncc_cpp_ptafieldmulti_gate` below, single-layer member-function-pointer PTA
  forms are covered by `ncc_cpp_mfnpta_gate` below, and multi-layer
  pointer-to-member-pointer nested forms are covered by `ncc_cpp_mfpta2_gate`
  below; no new scratch words.

- **Multi-layer pointer qualifiers in nested PTA struct fields**
  (`tools/ncc_cpp_ptafieldmulti_gate.sh`): `pssfp`'s nested inner grouping now
  resets `W_FPM_DECMASK`/`W_FPM_DECBIT` and parses one or more pointer stars
  with per-layer qualifiers via `pssfp_qual_note`, incrementing `W_FPM_STARS`
  for extra inner layers and keeping the last star's flag in
  `W_FPM_OBJCONST`; existing `pssfp_plain_wrap`/`pssfp_stars_wrap` construct
  the pointer-to-const-pointer/function chain and field const marking.
  Positive covers default-initialized pointer-to-const-pointer-to-function,
  const top-object, pointer-to-pointer-to-function fields,
  copy/inheritance/constructor initialization, field reassignment,
  double-dereference calls, `sizeof` and function return values with host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover const
  top-object field reassignment (direct and inherited), const-pointer-layer
  mutation, wrong pointer-depth field init/assignment, const-drop field init,
  return-dimension mismatch, invalid call without dereference and unnamed
  multi-star field (`!C000B`/`!C0048`/`!C0008`/`!C0017`), rejected by both
  hosts.  Limits: multi-layer member-function-pointer multi-star fields are
  covered by `ncc_cpp_mfpta2_gate` below (single-layer member-function-pointer
  PTA fields are covered by `ncc_cpp_mfnpta_gate` below); static multi-star
  PTA out-of-line definitions are covered by `ncc_cpp_oolstaticpta_gate`
  below; no new scratch words.

- **Out-of-line member definitions require matching class declarations**
  (`tools/ncc_cpp_oolmethod_gate.sh`): `ool_method_decl_check` was added after
  out-of-line method, PTA-return member, constructor, destructor and
  conversion-operator definitions, initially scanning `SK_FUNC` symbols for
  another entry with the same mangled name and matching parameter/const/ref-
  qualifier signature via `sym_same_sig` and reporting `!C0048` when no prior
  in-class declaration exists.  Positive covered overloaded/const/static
  methods, constructors/destructors and value/const conversion operators with
  conversion/call output and host clang++/g++ C++17 parity and native x86-64;
  10 negatives covered undeclared ordinary/conversion/constructor/destructor/
  static/PTA-return definitions, wrong const/parameter/ref-qualifier
  definitions and const conversion-operator declaration mismatch (`!C0048`),
  rejected by both hosts.  Limits at introduction: duplicate definitions after
  an existing declaration and in-class definition duplicates remained
  accepted; those are now covered by `ncc_cpp_oolredef_gate` below, while
  duplicate in-class member function declarations are covered by
  `ncc_cpp_memberdup_gate` below and duplicate data members/field-method
  conflicts by `ncc_cpp_datadup_gate` below and class-scoped type names/aliases
  and alias/field/method conflicts by `ncc_cpp_typdup_gate` below (class-scoped
  enumerator conflicts are covered by `ncc_cpp_enumconf_gate` below); no new
  scratch words in that slice.

- **Out-of-line static multi-star PTA definitions**
  (`tools/ncc_cpp_oolstaticpta_gate.sh`): `p_at_out_static_ptr` recognizes
  the nested direct grouping `(* (* [quals] [* [quals]]* Class::name`
  lookahead; `pde_out_static_ptr` parses the inner stars/qualifiers with
  `pssfp_qual_note` into `W_FPM_DECMASK`/`W_FPM_STARS`/`W_FPM_OBJCONST`,
  reuses qualified class/nested-class/member resolution, consumes the inner
  grouping `)` plus `(params)` plus outer `)` and `[N]`, wraps the return PTA
  from `W_FPM_DEFRET`/`W_FPM_DEFCONST`, builds `TY_FUNC` and wraps extra
  pointer layers with `ty_ptr`/`ty_ptr_const`.  Nested definitions also
  require exact type equality via `ty_exact_same` after the existing
  pointer-const/static checks.  Positive covers pointer-to-const-pointer-to-
  function, pointer-to-pointer-to-function, const top-object field,
  nested-class qualified definitions, calls/double-deref and `sizeof` with
  host clang++/g++ C++17 parity and native x86-64; 10 negatives cover missing
  declaration, const-layer/base mismatch, return-dimension/parameter
  mismatch, unknown class qualification, top-object const mismatch, extra
  pointer-depth mismatch and wrong initializer (`!C0048`), rejected by both
  hosts.  Limits: nested member-function-pointer PTA static definitions are
  covered by `ncc_cpp_oolstaticmfp_gate` below, while multi-layer
  pointer-to-member-pointer star forms remain open; no new scratch words.

- **Pointer-to-member-function returning pointer-to-array**
  (`tools/ncc_cpp_mfnpta_gate.sh`): `p_funcptr_decl` and `pssfp` now
  recognize an inner grouping `(Class[::Nested]::*...)` after the outer star,
  parse the qualified class with `p_memptr_pending`/`p_memptr_parse`, parse
  inner pointer qualifiers and trailing member-function const/ref/noexcept
  qualifiers, and reuse the NPTA return-pointer-to-array hook to build
  `TY_MFUNC`/field types.  `p_funcptr_type` recognizes abstract
  `(*(Class::*)(params)[cv/ref/noexcept])[N]` forms for typedef/using/cast
  type-ids, storing the class in existing memptr slots and parsing/applying
  trailing qualifiers before the outer grouping close.  `p_at_out_static_ptr`
  nested-name scanning now rejects `Class::*` member-pointer groupings so
  global nested-member declarators are not misclassified as out-of-line
  static data definitions.  Positive covers global/local declarations,
  typedef/using aliases, `static_cast`, default member initializers,
  copy/inheritance/constructor fields, nested-class member functions and const
  member functions with host clang++/g++ C++17 parity and native x86-64; 10
  negatives cover wrong target class/parameter/return-dimension/const-member
  mismatches, const object/field reassignment, wrong field initializer,
  using-alias mismatch and invalid `static_cast` (`!C0048`/`!C000B`), rejected
  by both hosts.  Limits: multi-layer pointer-to-member-pointer nested forms
  are covered by `ncc_cpp_mfpta2_gate` below; static member-function-pointer
  PTA field out-of-line definitions are covered by
  `ncc_cpp_oolstaticmfp_gate` below (single-layer) and
  `ncc_cpp_oolstaticmfp2_gate` below (multi-layer); no new scratch words.

- **Out-of-line static member-function-pointer PTA definitions**
  (`tools/ncc_cpp_oolstaticmfp_gate.sh`): `p_at_out_static_ptr`'s nested
  grouping scanner accepts `Class[::Nested]::*` followed by a qualified
  static member name (`S::pm`) while still rejecting global
  `(*(C::*p)(...))` member-pointer declarations.  `pde_out_static_ptr` adds a
  nested member-pointer branch that consumes the inner `(`, parses the member
  pointer class with `p_memptr_pending`/`p_memptr_parse`, records the member
  class/flag, pointer-object qualifiers and NPTA marker, then reuses
  qualified static-member resolution, outer grouping/parameter/`[N]`
  return-PTA handling, `TY_MFUNC` construction and exact `ty_exact_same`
  comparison.  Positive covers non-const/const member-function-pointer PTA
  statics, const member functions, const pointer objects, nested-class
  qualified owners, calls and output with host clang++/g++ C++17 parity and
  native x86-64; 10 negatives cover missing static member,
  return-dimension/parameter/member-class/const-operator/declared-name/
  static-flag mismatches, wrong target method class, wrong initializer and
  mismatched const pointer field (`!C0048`), rejected by both hosts.  Limits:
  multi-layer out-of-line static pointer-to-member-pointer definitions are
  covered by `ncc_cpp_oolstaticmfp2_gate` below; no new scratch words.

- **Reject duplicate out-of-line member definitions and declaration-only
  out-of-line members** (`tools/ncc_cpp_oolredef_gate.sh`): `p_func` clears
  new scratch flag `W_LP_LINKED` (`0xF09F1`) at entry; `link_proto_entry`
  sets it only when it binds the definition to an earlier unlinked `SK_FUNC`
  prototype with matching mangled name, cv/ref qualifier, arity and parameter
  type chain.  `ool_method_decl_check` now just requires `W_LP_LINKED` after
  out-of-line method, PTA-return member, constructor, destructor and
  conversion-operator definitions, replacing the previous symbol-table
  rescan.  Since a completed definition (inline or prior out-of-line) has
  `SY_ENTRY` set and cannot be linked again, duplicate out-of-line definitions
  and out-of-line declarations without a definition are rejected with
  `!C0048`, while overloaded/const/static/constructor/destructor/conversion
  definitions still bind to their in-class declarations.  Positive covers
  overloaded methods, const method, static method, constructors, destructor,
  conversion operator and an in-class inline method with host clang++/g++
  C++17 parity and native x86-64; 10 negatives cover duplicate out-of-line
  method definition, duplicate after an in-class inline definition, duplicate
  constructor/destructor/conversion/static method, out-of-line declaration
  followed by definition, lone out-of-line declaration, wrong parameter
  signature and const-method mismatch (`!C0048`), rejected by both hosts.
  Limit: duplicate in-class member function declarations are covered by
  `ncc_cpp_memberdup_gate` below and duplicate data members/field-method
  conflicts by `ncc_cpp_datadup_gate` below and duplicate class-scoped type
  names/aliases and alias/field/method conflicts by `ncc_cpp_typdup_gate`
  below, while class-scoped enumerator conflicts are covered by
  `ncc_cpp_enumconf_gate` below; new scratch `W_LP_LINKED` at `0xF09F1`.

- **Reject duplicate in-class member function declarations**
  (`tools/ncc_cpp_memberdup_gate.sh`): new `class_method_dup_check` scans
  earlier `SK_FUNC` symbols for the same mangled name (hash/length/name bytes)
  and matching parameter/const/ref signature via `sym_same_sig`, reporting
  `!C0048` on a duplicate.  It is called from `p_func` only when `W_DEFER_SIG`
  is set (the deferred class-member signature phase) and after
  `func_retconst_conflict_check`, so differing return types keep the existing
  `!C0061` conflict diagnostic; out-of-line definitions and free functions are
  unaffected.  Overloads differing in parameter types, const/ref qualification
  or owning class remain distinct.  Positive covers methods, method overloads,
  const/static methods, constructors, destructor, conversion operator,
  lvalue/rvalue-qualified method overloads and in-class inline method
  overloads with host clang++/g++ C++17 parity and native x86-64; 10 negatives
  cover duplicate declarations, declaration plus inline definition, duplicate
  inline definitions, static/const duplicates, duplicate constructor
  declarations/definitions, destructor duplicates, duplicate conversion
  operators and duplicate ref-qualified methods (`!C0048`), rejected by both
  hosts.  Limits: duplicate data members/field-method conflicts are covered
  by `ncc_cpp_datadup_gate` below, and duplicate nested types/typedefs/using
  aliases plus field/typedef and method/typedef conflicts are covered by
  `ncc_cpp_typdup_gate` below and class-scoped enumerator conflicts by
  `ncc_cpp_enumconf_gate` below; no new scratch words.

- **Reject duplicate in-class data members and data/method name conflicts**
  (`tools/ncc_cpp_datadup_gate.sh`): new `class_data_name_check` scans the
  current class's `TY_MEM` entries (published on every append, including
  nested down-arena classes) and compares each named member symbol with the
  current token via `sym_name_eq`, reporting `!C0048` on duplicate names.  It
  is called before symbol creation for static scalar/array members
  (`pss_static_go`), pointer/PTA/function-pointer members (`pssfp_name`) and
  ordinary/bit-field/comma members (`pss_mem_name`).  `p_method_define` also
  checks ordinary in-class method names (`W_DEFER_SIG`, `W_DEFKIND == 0`)
  against the completed data table, rejecting data/method conflicts in either
  declaration order while leaving out-of-line definitions,
  constructors/destructors, overloads and inherited same-name fields distinct.
  Positive covers inherited same-name field hiding, comma declarators, static
  field, PTA field and static PTA field with output and host clang++/g++ C++17
  parity and native x86-64; 10 negatives cover duplicate fields, static/field
  conflict, duplicate statics, duplicate PTA/static-PTA fields, duplicate
  comma declarators, field-then-method, method-then-field,
  static-then-method and method-then-static conflicts (`!C0048`), rejected by
  both hosts.  Limits: duplicate nested types/typedefs/using aliases,
  nested/enum tag redefinitions and alias/field/method conflicts are covered
  by `ncc_cpp_typdup_gate` below and class-scoped enumerator conflicts by
  `ncc_cpp_enumconf_gate` below; no new scratch words.

- **Reject duplicate class-scoped type names/aliases and alias conflicts**
  (`tools/ncc_cpp_typdup_gate.sh`): added symbol metadata bit
  `SY_USED_CDEF` (`0x00040000`) marking nested class and enum tags whose body
  is complete; `pss_final` sets it for nested class tags and the enum body
  close sets it for class-scoped enum tags, so a second definition body
  reports `!C0048` while forward declarations and tag references remain legal.
  New `class_alias_decl_check` rejects existing class-scoped type names via
  `ctype_find_direct` and data-member table matches via
  `class_table_name_match` when parsing class-scoped typedef, using and
  function-pointer-typedef names.  `class_data_name_check` now also rejects
  ordinary typedef/using aliases sharing a spelling with data members or
  methods while still allowing nested class/enum tags to share spellings with
  data/method names.  `pss_nested_tag_sym` and class-scoped enum tag creation
  reject existing non-tag type conflicts and duplicate definition bodies.
  Positive covers typedef/using aliases, repeated nested class forward
  declarations, nested class definition, enum definition plus pointer
  reference and field/method use with host clang++/g++ C++17 parity and native
  x86-64; 10 negatives cover duplicate nested class, typedef, using, mixed
  typedef/using, duplicate enum, nested-class/typedef conflict, using/enum
  conflict, field/typedef, typedef/method and using/field conflicts
  (`!C0048`), rejected by both hosts.  Limits: class-scoped enumerator
  conflicts are covered by `ncc_cpp_enumconf_gate` below; duplicate
  using-declarations remain open; no new `W_*` scratch words (new symbol
  metadata bit `SY_USED_CDEF` in `SY_USED`).

- **Reject class-scoped enumerator conflicts** (`tools/ncc_cpp_enumconf_gate.sh`):
  new `class_unscoped_enum_match` scans `SK_ENUM` symbols owned by the class
  and ignores scoped enumerators (`SY_USED_ESCP`) to find matching spellings.
  `class_data_name_check` and `class_alias_decl_check` now call it, so data
  members, in-class methods (via the deferred signature check) and
  typedef/using aliases reject collisions with unscoped enumerators in either
  declaration order.  Creating an unscoped class enumerator calls
  `class_data_name_check` before symbol creation, rejecting duplicate
  unscoped enumerators within/across enums and collisions with data/aliases.
  Creating a scoped class enumerator calls new
  `class_scoped_enum_dup_check`, which scans only scoped enumerators of the
  same enum tag (`SY_OFF`/`W_ENUM_TAG`), so same-name scoped enumerators in
  different scoped enums and coexisting scoped/unscoped spellings remain
  legal.  Positive covers unscoped/scoped enums sharing names, scoped enum
  names sharing a field name, nested class tags sharing an unscoped
  enumerator name, and runtime qualified enum values with host clang++/g++
  C++17 parity and native x86-64; 10 negatives cover duplicate unscoped
  same-enum, duplicate scoped same-enum, duplicate unscoped across enums,
  enum/field both orders, enum/method both orders, enum/typedef both orders
  and enum/using conflict (`!C0048`), rejected by both hosts.  Limit:
  duplicate using-declarations are covered by `ncc_cpp_usingdup_gate` below;
  no new scratch words.

- **Reject duplicate/conflicting class-scope using-declarations**
  (`tools/ncc_cpp_usingdup_gate.sh`): added symbol metadata bit
  `SY_USED_UTYPE` (`0x00020000`) marking type aliases materialized by using
  declarations and stored the target symbol index+1 in the unused `SY_ARG`
  slot.  New `class_using_type_check` rejects using-type names overlapping
  data members, unscoped enumerators or `SK_USING` records, rejects duplicate
  same-target using aliases and differing type/const aliases, and preserves
  valid different-base same-type using declarations, same-type prior typedefs
  and existing nested/enum tags.  New leaf helper
  `class_defer_method_match` scans the current class's deferred method entries
  (kinds 0/3, IDENT token bytes) so a field using-declaration after a prior
  method name is rejected while using-then-method order remains legal.  Field
  using creation calls `class_data_name_check`, `class_defer_method_match` and
  `using_find_direct` duplicate-record check; unscoped enum constant using
  calls `class_unscoped_enum_match`; method using creation calls
  `class_data_name_check` plus `using_method_dup_check`, which rejects only an
  earlier method using record with the same target symbol so separate bases
  can still introduce same-named overload sets.  Positive covers basic
  data/method/type using runtime output plus legal multi-base same-name
  methods/types, using-then-own-field/method, method-then-using, using then
  overload, typedef-then-same-type-using and nested-tag-then-using-type with
  host clang++/g++ C++17 parity and native x86-64; 10 negatives cover
  duplicate data/method/type using, duplicate data using across bases,
  conflicting type using across bases, prior field/method/typedef versus field
  using, prior differing typedef versus type using and data using followed by
  type using (`!C0048`), rejected by both hosts.  Limits: using of
  constructors/destructors/operators, namespace/block-scope using and
  combining using with same-name derived overloads remain open as before; no
  new `W_*` scratch words (new symbol metadata bit `SY_USED_UTYPE` in
  `SY_USED`, target in unused `SY_ARG` slot).

- **Multi-layer pointer-to-member-pointer nested PTA declarators**
  (`tools/ncc_cpp_mfpta2_gate.sh`): `p_funcptr_decl`'s
  `pfpd_nested_member` now resets `W_FP_DECMASK`/`W_FP_DECBIT`, parses baseline
  member-pointer qualifiers, records that layer's const bit, loops any extra
  `*` layers after `Class::*` incrementing `W_FP_STARS` and collecting
  per-layer qualifiers, letting existing `pfpd_wrap`/finalize wrap extra
  pointers and apply top-level object const.  `pssfp_nested_member` mirrors
  this for fields using `W_FPM_DECMASK`/`W_FPM_DECBIT`/`W_FPM_STARS` and
  `pssfp_qual_note`.  `p_funcptr_type`'s `pfat_nested_member` resets
  `W_FP_TCMASK`/`W_FP_TCBIT`, records baseline member-pointer const and
  increments stack star count (`-4`) for each extra layer so `pfat_wrap`
  builds pointer-to-member-pointer chains for using aliases and `static_cast`
  type-ids while trailing method qualifiers still apply.  Positive covers
  global/local/field/using/static_cast forms, const top-object and const
  member-pointer layers, double-dereference calls and runtime output with host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover const-drop
  init/cast, top-object const reassignment, local/field const member-pointer
  layer mutation, bad single-deref call, unknown class, missing member-pointer
  star syntax, unnamed field and missing outer `)` (`!C000B`/`!C0044`/
  `!C0017`/`!C000A`), rejected by both hosts.  Limits: out-of-line static
  multi-layer member-function-pointer definitions are covered by
  `ncc_cpp_oolstaticmfp2_gate` below; member-pointer-chain conversion depth/
  class/parameter/dimension diagnostics are covered by
  `ncc_cpp_mfptaconv_gate` below (pointer-field default-member-initializer
  conversion checks are covered by `ncc_cpp_defptr_gate` and reference/class/
  union field checks by `ncc_cpp_defall_gate` below; broader scalar conversion
  diagnostics remain open); no new scratch words.

- **Out-of-line static multi-layer pointer-to-member-pointer PTA
  definitions** (`tools/ncc_cpp_oolstaticmfp2_gate.sh`):
  `p_at_out_static_ptr`'s nested member-pointer lookahead now skips extra `*`
  layers and optional qualifiers after `Class::*` before the qualified static
  member name.  `pde_out_static_ptr`'s nested member branch resets
  `W_FPM_DECMASK`/`W_FPM_DECBIT`/`W_FPM_STARS`, parses baseline member-pointer
  qualifiers with `pssfp_qual_note`, loops extra `*` layers incrementing
  `W_FPM_STARS` and collecting per-layer const bits, then copies
  `W_FPM_OBJCONST` to `W_FPM_OUTCONST` for top-object const matching.
  `pde_osp_mfp_build` wraps `ty_mfunc` with extra pointer layers using DECMASK
  bits via `ty_ptr`/`ty_ptr_const` before the existing exact type/const
  checks.  Positive covers static multi-layer pointer-to-member-pointer PTA
  members, const middle member-pointer layer (compile/type match),
  top-object const pointer and runtime double-dereference calls with host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover missing
  static member, return-dimension/parameter/member-class/top-const/middle-
  const/pointer-depth/declared-name mismatches, non-static field instead of
  static and unknown owner/class qualifications (`!C0048`/`!C0017`), rejected
  by both hosts.  Limits: member-pointer-chain conversion depth/class/
  parameter/dimension diagnostics are covered by `ncc_cpp_mfptaconv_gate`
  below; pointer-field default-member-initializer conversion checks are
  covered by `ncc_cpp_defptr_gate` and reference/class/union field checks by
  `ncc_cpp_defall_gate` below, while broader scalar conversion diagnostics
  remain open; no new scratch words.

- **Member-pointer-chain conversion diagnostics**
  (`tools/ncc_cpp_mfptaconv_gate.sh`): new `mptr_chain_conv_check` unwraps
  `TY_PTR` layers on target/source and records pointer depth; when terminal
  types include `TY_MFUNC`/`TY_MEMPTR`, it requires matching pointer depth and
  terminal kind, exact member-pointer class and function signature (with
  noexcept-removal allowance) for member-function-pointer chains, or exact
  type for data-member-pointer chains.  Scalar/null non-pointer sources remain
  allowed, direct depth-0 member-pointer conversions keep existing base/derived
  class-conversion rules, and non-member pointer pairs pass through unchanged.
  Called from `funcptr_conv_check` after existing function-pointer-chain and
  member-pointer class checks, so implicit/static/assignment/cast paths through
  `px_cast_stack` enforce these rules.  Positive covers exact
  global/local/field/assignment/static_cast conversions, adding a middle const
  layer, null initialization and runtime double-dereference output with host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover wrong pointer
  depth, return-dimension mismatch (global/local/assignment/alias/static_cast),
  const-member-function mismatch and wrong target class (init/assignment)
  (`!C0048`), rejected by both hosts.  Limits: pointer-field default-member-
  initializer conversion checks are covered by `ncc_cpp_defptr_gate` below and
  reference/class/union field checks by `ncc_cpp_defall_gate` below; broader
  scalar conversion diagnostics remain open; no new scratch words.

- **Top-level volatile return qualification**
  (`tools/ncc_cpp_volret_gate.sh`): `p_typespec` now records `KW_VOLATILE`
  in new scratch word `W_TVOL` (`0xF09F2`) separately from const and resets
  it; `p_ptr_suffix` clears `W_TVOL` when a pointer, reference or
  member-pointer layer wraps the base type so only top-level return
  qualifiers reach `p_func`.  `p_func` captures `W_TVOL` into
  `W_FUN_RETVOL` (`0xF09F3`), zeroes it for constructors/destructors, and
  stamps new symbol bit `SY_USED_RETVOL` (`0x00010000`) alongside
  `SY_USED_RETCONST`.  `func_retconst_conflict_check` compares a combined
  const/volatile return-cv mask (const=1, volatile=2) across matching
  name/parameter signatures, reporting `!C0061` on volatile return mismatches.
  Positive covers volatile free-function prototypes/definitions and
  non-const/const member-function definitions with runtime output and host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover free
  prototype/definition mismatches both ways, conflicting prototypes both
  ways, member declaration/definition mismatches both ways, static member
  mismatch, const/volatile combination mismatches both ways and const
  member-function mismatch (`!C0061`), rejected by both hosts.  Limits:
  function/member-pointer type, typedef/using alias, struct field and static
  definition volatile return cv are covered by `ncc_cpp_volptr_gate` below;
  volatile pointee/pointer-to-array element/reference qualification and
  object volatile enforcement remain open; new scratch
  `W_TVOL`/`W_FUN_RETVOL` occupy `0xF09F2`..`0xF09F3`.

- **Volatile return cv in function/member-pointer types and aliases**
  (`tools/ncc_cpp_volptr_gate.sh`): `TY_FUNC` `TY_SIGN` bit 6 (64) now
  records top-level return volatile via `ty_func_is_retvol`/
  `ty_func_set_retvol`, and `ty_func_same` compares it.  Existing return-const
  saved globals become 2-bit cv masks (const=1, volatile=2):
  `W_FP_RETCONST` (`p_funcptr_decl`), `W_FPT_RETCONST` (`p_funcptr_type`,
  saved/restored across parameter lists), `W_FT_RETCONST`
  (`p_func_type_from_params`), `W_FR_RETCONST` (friend declarations),
  `W_FPM_BCONST` (`pssfp` fields) and `W_FPM_DEFCONST` (out-of-line static
  pointer definitions).  Capture combines `W_TCONST`/`W_TVOL`; pointer-to-
  array const checks test bit 0; function-type construction calls
  `ty_func_set_retconst`/`ty_func_set_retvol` from bits 0/1.  Deferred member,
  conversion-operator and friend record word 158 stores the cv mask and replay
  splits it into `W_TCONST`/`W_TVOL` before `p_method_define`/`p_func`;
  `ty_func_from_sym`/`ty_func_from_method` propagate `SY_USED_RETVOL`
  (`0x00010000`).  Positive covers volatile function-pointer typedef/using,
  function-type alias, member-function pointer, struct function/member-pointer
  fields, static-field out-of-line definition, `static_cast` and const-
  volatile combination with runtime output and host clang++/g++ C++17 parity
  and native x86-64; 10 negatives cover plain/volatile pointer init mismatches
  both ways, typedef/using alias mismatches, member-pointer return mismatch,
  field assignment mismatch, call-argument mismatch, `static_cast` mismatch,
  const-volatile to volatile mismatch and reassignment mismatch
  (`!C0048`/`!C000B`), rejected by both hosts.  Limits: volatile pointee,
  pointer-to-array element, reference qualification and object volatile
  enforcement remain open; no new scratch words.

- **Declaration-time pointer-field default initializer checks**
  (`tools/ncc_cpp_defptr_gate.sh`): `p_member_definit_begin` stores the
  field's final member type in default-initializer record word 152.  New
  `validate_default_ptr_inits` is called from `pss_final` after deferred
  methods and friend replay; it scans `NCC_DEFINIT` records for the completed
  class whose member kind is `TY_PTR`/`TY_MFUNC`/`TY_MEMPTR`, emits a dummy
  direct address via `px_addr_g`, and trial-replays `emit_definit_store` so
  invalid conversions are diagnosed even when the class is never constructed.
  Parser state is restored by `emit_definit_store`; IR/frame/global/temp/
  guard/cleanup/string-pool state is saved on the C stack and restored after
  each trial.  Positive covers pointer, function-pointer, volatile-return
  function-pointer, member-function-pointer, volatile-member-pointer and
  multi-layer pointer-to-member-pointer PTA field default initializers
  (including const middle layer) with runtime output and host clang++/g++ C++17
  parity and native x86-64; 10 negatives cover wrong target class, return-
  dimension/parameter/const-member mismatch, wrong pointer depth, const-drop
  member-pointer init, volatile/plain function-pointer mismatches both ways,
  volatile member-pointer mismatch and const pointee drop
  (`!C0048`/`!C000B`), rejected by both hosts.  Limits: pointer-like fields
  were covered at that slice; reference and class/union fields are now covered
  by `ncc_cpp_defall_gate` and braced array fields by
  `ncc_cpp_defarray_gate` below, while braced scalar default-initializer
  validation is covered by `ncc_cpp_defscalar_gate` below, style-0 scalar
  declaration-time validation is covered by `ncc_cpp_defscalar0_gate` below
  and broader scalar conversion diagnostics remain open; no new scratch words.

- **Reference/class default member initializer declaration-time checks**
  (`tools/ncc_cpp_defall_gate.sh`): extended `validate_default_ptr_inits`
  (called at `pss_final`) to trial-replay default initializer records for
  `TY_REF`, `TY_STRUCT` and `TY_UNION` fields in addition to pointer/member-
  pointer chains, still using dummy direct address + `emit_definit_store` and
  restoring compiler state after each trial.  Array and plain scalar fields
  remain on constructor-replay timing because array brace replay support and
  broader scalar conversion diagnostics are separate.  Positive covers scalar,
  pointer, reference, function-pointer and class-typed default member
  initializers with runtime output and host clang++/g++ C++17 parity and native
  x86-64; 10 negatives cover reference binding to rvalue/braced rvalue, class
  constructor wrong arity (`A(1)`, `A(1,2)`, `A()`/empty braces), explicit
  copy-initialization, braced initializer wrong arity, direct-brace wrong arity
  and pointer braced excess elements (`!C0054`/`!C0029`/`!C005D`/`!C0023`),
  rejected by both hosts.  Limits: array default-initializer replay/validation
  is now covered by `ncc_cpp_defarray_gate` below; braced scalar default-
  initializer validation is covered by `ncc_cpp_defscalar_gate` below, while
  style-0 scalar declaration-time validation is covered by
  `ncc_cpp_defscalar0_gate` below and broader scalar/class conversion
  diagnostics remain open; no new scratch words.

- **Array default member initializer support and validation**
  (`tools/ncc_cpp_defarray_gate.sh`): `emit_definit_store` now has a
  `TY_ARRAY` branch: for style-1 braced array default initializers it drops the
  high word of a two-word target address pair (`W_DI_AW == 2`) and calls
  `p_init_braced` with the array member type; style-0 forms fall back to the
  prior scalar path.  `validate_default_ptr_inits` now includes `TY_ARRAY`, so
  invalid array default initializers are diagnosed at class completion even
  when the class is unused.  Positive covers 1D int, 2D int, pointer and
  class-object array default member initializers with runtime indexed/pointer/
  object values and host clang++/g++ C++17 parity and native x86-64; 10
  negatives cover 1D excess elements, nested row excess, unsized array
  initializer, class element missing ctor, class array excess, explicit element
  conversion, nested-brace excess, flat 2D excess, missing closing brace and
  pointer-array excess (`!C0023`/`!C0029`/`!C005D`/`!C0017`), rejected by both
  hosts.  Limits: char-array string default initializer playback and
  non-braced array initializer handling are covered by
  `ncc_cpp_defstrarr_gate` below; overlong string literal diagnostics are
  covered by `ncc_cpp_strfit_gate` below; brace-wrapped string array
  initializers are covered by `ncc_cpp_bracestr_gate` below, while braced
  scalar default-initializer validation is covered by
  `ncc_cpp_defscalar_gate` below and scalar style-0 declaration-time
  validation is covered by `ncc_cpp_defscalar0_gate` below; no new scratch
  words.

- **String/non-braced array default member initializers**
  (`tools/ncc_cpp_defstrarr_gate.sh`): `emit_definit_store`'s `TY_ARRAY`
  branch now distinguishes style-1 braced arrays (`p_init_braced`) from
  style-0 forms: a style-0 array default initializer must start with a string
  literal token and is replayed via `p_str_init_stack` after dropping the high
  word of a two-word target address; any non-string style-0 array default
  initializer reports `!C0023`.  String-type mismatches (non-char element,
  wrong prefix kind, 2D array base) are rejected by `p_str_seq_array_ok` with
  `!C0061`.  Declaration-time validation already includes `TY_ARRAY`, so
  invalid style-0 array initializers are diagnosed even for unused classes.
  Positive covers char-array string literals of exact/fit lengths, braced char
  arrays and runtime byte values with host clang++/g++ C++17 parity and native
  x86-64; 10 negatives cover scalar/address/pointer non-string initializers and
  array-expression initializer (`!C0023`), plus int/pointer/2D arrays and wrong
  string-prefix literals (`!C0061`), rejected by both hosts.  Limits: overlong
  string literal diagnostics for char arrays are covered by
  `ncc_cpp_strfit_gate` below; brace-wrapped string array initializers are
  covered by `ncc_cpp_bracestr_gate` below; braced scalar default-initializer
  validation is covered by `ncc_cpp_defscalar_gate` below and plain-scalar
  style-0 declaration-time validation is covered by
  `ncc_cpp_defscalar0_gate` below; no new scratch words.

- **Overlong char-array string initializer diagnostics**
  (`tools/ncc_cpp_strfit_gate.sh`): new `str_seq_fit_check` takes an array type,
  saves lexer state, counts string code units including NUL via
  `p_str_seq_count`, restores lexer state, compares against `ty_count(array)`,
  and reports `!C0061` when units exceed the array count (C++ requires room for
  the terminating NUL; exact-fit without NUL is rejected like clang/g++).
  Called from both `p_str_init` (global/local/static declaration paths) and
  `p_str_init_stack` (stack/default-init array path) after
  `p_str_seq_array_ok`, replacing silent truncation with diagnostics.  Positive
  covers exact-fit+fit char-array string default initializers with runtime
  bytes and host clang++/g++ C++17 parity and native x86-64; 10 negatives cover
  field/global/local/static-global/static-local overlong char arrays,
  exact-fit-without-NUL, adjacent concatenation overrun, 2D row overrun and
  field string longer by one (`!C0061`), rejected by both hosts.  Limits:
  brace-wrapped string array initializers are covered by
  `ncc_cpp_bracestr_gate` below; braced scalar default-initializer validation
  is covered by `ncc_cpp_defscalar_gate` below and plain-scalar style-0
  declaration-time validation is covered by `ncc_cpp_defscalar0_gate` below;
  no new scratch words.

- **Braced scalar default member initializer declaration-time checks**
  (`tools/ncc_cpp_defscalar_gate.sh`): `p_member_definit_begin` now calls
  `p_peek` before `snap_save` so default-init records retain the lookahead
  token after the initial leading token.  `validate_default_ptr_inits` also
  validates scalar (non-pointer/ref/array/class/union) fields when the
  initializer is style-1 braced, except nested-brace scalar forms (host warning
  extension) and identifier-first braced expressions (class conversion forms
  retaining prior timing).  Scalar style-0 default initializers remain on
  existing constructor-replay timing to avoid unrelated scalar conversion
  diagnostic gaps.  Positive covers scalar style-0/braced defaults,
  nested-brace warning compatibility, skipped identifier conversion and runtime
  output with host clang++/g++ C++17 parity and native x86-64; 10 negatives
  cover excess braced elements for int/double/bool/long long/char/float/
  unsigned and multi-element/zero-padded forms (`!C0023`), rejected by both
  hosts.  Limits: brace-wrapped string array initializers are covered by
  `ncc_cpp_bracestr_gate` below, scalar style-0 declaration-time validation is
  covered by `ncc_cpp_defscalar0_gate` below and narrowing conversion
  diagnostics remain open; no new scratch words.

- **Brace-wrapped string array initializers and array-type preservation**
  (`tools/ncc_cpp_bracestr_gate.sh`): new `p_brace_str_init_p` detects a brace
  list starting with a string literal for scalar-element arrays; declaration
  brace paths in `p_decl`/`p_decl_external` call `p_str_init`, and
  `p_init_braced`'s array path duplicates the base and calls
  `p_str_init_stack`, then accepts an optional trailing comma and expects `}`
  (extra elements report `!C0023`).  The scalar `p_init_braced` path rejects
  string literals initializing arithmetic scalars with `!C0061`, covering
  over-braced forms such as `char s[4] = {{"abc"}}`.  `p_infer_str_array` now
  also deduces bounds for unsized `{"abc"}` braced string arrays (including
  adjacent strings).  `p_arr_pre` marks provisional unsized-array types in
  the high `TY_SIGN` bit, `ty_array` skips those provisional entries in its
  cache, and `p_arr_fix` only shrinks marked provisional types so partial
  braced initializers of explicit arrays can no longer mutate shared interned
  array types (which previously corrupted later class default member
  initializer array bounds).  Positive covers global/local/static/field/2D/
  wide/nested-brace-wrapped strings, adjacent strings, trailing comma, empty
  braces, pointer arrays, explicit partial braced arrays before default member
  initialization and unsized braced bound deduction with runtime bytes/sizeof
  and host clang++/g++ C++17 parity and native x86-64; 12 negatives cover
  field/global/local overlong arrays, extra braced elements, static-global
  adjacent overrun, 2D row overrun, over-braced strings, narrow/wide prefix
  mismatch and int array string initialization (`!C0061`/`!C0023`), rejected
  by both hosts.  Limits: unbraced scalar string-literal pointer-to-arithmetic
  conversion diagnostics are covered by `ncc_cpp_ptrarith_gate` below; no new
  scratch words.

- **Pointer-to-arithmetic conversion diagnostics**
  (`tools/ncc_cpp_ptrarith_gate.sh`): `px_cast_stack` now rejects implicit
  (`W_CONV_EXPLICIT == 0`) and `static_cast` (`W_CAST_KIND == 2`) conversions
  from pointer-like sources (`TY_PTR`/`TY_MEMPTR`/`TY_MFUNC`/`TY_ARRAY`/
  `TY_FUNC`) to non-bool arithmetic targets via `kind_is_arith`, reporting
  `!C0048` through the existing `NCC_PTRERR` call-depth deferral so tentative
  overload argument parsing discards invalid candidates.  Pointer-to-`bool`
  remains valid in implicit, `static_cast`, assignment, argument and return
  contexts; C-style pointer-to-integer casts and `reinterpret_cast<long long>`
  remain permissive.  Positive covers bool initialization/assignment/
  `static_cast`, C-style pointer-to-long-long, `reinterpret_cast<long long>`,
  overloaded `f(const char*)` vs `f(int)` selection, bool parameter/return and
  runtime output with host clang++/g++ C++17 parity and native x86-64; 12
  negatives cover local char/int initializers, global char initializer,
  assignment, return, int function argument, double initializer,
  `static_cast<int>`, functional `int("abc")`, used class style-0 default
  member initializer, member assignment and enum initializer (`!C0048`),
  rejected by both hosts.  Limits: style-0 scalar default-member
  declaration-time validation is covered by `ncc_cpp_defscalar0_gate` below,
  while pointer-size-dependent `reinterpret_cast<int>` and broader scalar
  conversion/narrowing diagnostics remain open; no new scratch words.

- **Style-0 scalar default member initializer validation**
  (`tools/ncc_cpp_defscalar0_gate.sh`): `validate_default_ptr_inits` scalar
  branch now trial-replays style-0 expression initializers at class completion
  instead of deferring them to constructor replay, while style-1 braced scalar
  fields keep their existing nested-brace and identifier-first skip rules.
  This rejects invalid pointer-to-arithmetic initializers, undeclared
  identifiers/calls, malformed expressions, unconvertible class values,
  invalid assignment/sizeof operands and pointer arithmetic even for unused
  classes.  Positive covers arithmetic, narrowing copy-init `double` to `int`,
  pointer-to-bool, earlier-member and global references, C-style pointer-to-
  `long long` cast, `sizeof`, class conversion construction with explicit
  constructor/`operator int` and runtime output with host clang++/g++ C++17
  parity and native x86-64; 12 negatives cover string/address/function-pointer
  to int, double from string, `static_cast<int>`, pointer addition (`!C0048`),
  undeclared identifier (`!C0006`), malformed expression (`!C0007`),
  unconvertible class value (`!C0029`), undeclared call (`!C0008`), invalid
  assignment and `sizeof` type (`!C000A`), rejected by both hosts.  Limits:
  pointer-size-dependent `reinterpret_cast<int>`, `nullptr`-to-integer and
  narrowing list-init diagnostics remain open; functional-cast class
  temporaries without user-declared constructors are covered by
  `ncc_cpp_fcastval_gate` below; no new scratch words.

- **Class functional-cast value-initialization without user constructors**
  (`tools/ncc_cpp_fcastval_gate.sh`): `pp_fcast` paren path now checks
  `sym_ctor_lookup` after consuming `(`; when the class has no user-declared
  constructor and the lookahead is `)`, it consumes the empty parens,
  zero-initializes the temporary via `p_zero_range(mode, base, size)`, then
  calls `emit_implicit_construct_direct(mode, base, type, 0)` to apply default
  member initializers, base construction, class-member construction and vptr
  setup before converging on shared temporary registration.  Brace
  functional casts retain the existing aggregate path.  `px_cast_stack` also
  rejects class/union sources targeting arithmetic types when no conversion
  operator applies (`!C0029`), preserving missing-conversion diagnostics.
  Positive covers plain aggregate zero-init, default member initializers
  referencing earlier members, class-typed member construction with user
  constructor, base-class construction with user constructor,
  conversion-operator functional cast to `int` and runtime output with host
  clang++/g++ C++17 parity and native x86-64; 10 negatives cover missing
  default constructor `A(int)`, copy-constructor-only `A(const A&)`, aggregate
  `A(1)`, private default constructor (`!C0058`), abstract class (`!C005A`),
  `new A()` missing default constructor, wrong arity `A(1,2)`, mixed
  `A()`/`A(1)` aggregate and class-to-arithmetic conversion without a
  conversion operator for `int`/`bool` (`!C0029`), rejected by both hosts.
  Limits: `new T()` value-init without a user constructor, narrowing list-init
  diagnostics and `nullptr`-to-integer remain open; no new scratch words.

## What else works

- **Data classes and access labels** (`tools/ncc_cpp_class_gate.sh`):
  `class` is accepted anywhere `struct` is (including tagged elaborations)
  and produces the same layout; `public:`, `private:` and `protected:`
  labels are parsed and enforced as described below.  Nested class members,
  `sizeof`, and heap use through `new`/`delete` work.  Non-virtual
  single/multiple inheritance and basic single-base virtual dispatch are
  supported, including polymorphic multiple inheritance with a single
  primary polymorphic base plus non-polymorphic mixins; multiple polymorphic
  bases and virtual inheritance are not yet implemented (pointer/reference
  `dynamic_cast`, `typeid` and the contextual `std::type_info` API work).
- **`new` / `delete`** (`tools/ncc_cpp_new_gate.sh`): scalar `new T`,
  array `new T[n]`, value-initialised `new T(init)` and `new T`
  for struct/class types, plus `delete` and `delete[]`; lowered to the
  builtin allocator (`malloc`/`free`) with the object typed `T*`.
  Class arrays (`new T[n]`, `delete[]`) carry an 8-byte-or-aligned length
  cookie: `new T[n]` allocates the cookie plus elements, stores `n`, runs a
  runtime default-constructor loop, and `delete[]` reads the cookie and runs
  a reverse destructor loop before freeing the raw block.  Local arrays of
  class type unroll their default constructor/destructor loops (constant
  bound).  Placement `new` (`new (ptr) T`, `new (ptr) T(args)`,
  `new (ptr) T[n]` for scalar and class types;
  `tools/ncc_cpp_placement_gate.sh`) constructs in place and returns the
  placement pointer without allocating; placement class arrays run a
  runtime default-constructor loop.
- **In-class and out-of-line member functions and `this`**
  (`tools/ncc_cpp_method_gate.sh`): methods are registered under a
  mangled `M<type>_<name>` symbol with a hidden first parameter `this`
  (type `C*`) and called through `.`/`->` on objects, pointers, nested
  members and other methods (`this->m()`, recursion).  In-class
  declarations/prototypes and definitions work, and the `::` token now
  exists so `Ret Class::method(...) { ... }` can be defined out of line
  (it reuses the prototype symbol).  Inside a method, bare member names
  work for both data (`x` = `this->x`, nested `p.x`) and methods;
  a local/parameter or global of the same name takes precedence over
  the member for now.  Arguments, return values, loops and multiple
  classes work.  Constructors/destructors, access enforcement, overloads,
  static members and single inheritance/basic virtual dispatch are
  supported.
- **Constructors and destructors** (`tools/ncc_cpp_ctor_gate.sh`):
  `Class(...)` and `~Class()` can be declared/defined inline and out of
  line (`Class::Class(...)`, `Class::~Class()`); they are registered as
  `M<type>_ctor` / `M<type>_dtor` with the hidden `this` parameter and
  honour access labels (private ctor/dtor rejected with error 88 outside
  the class).  Local declarations construct automatically — `P a(5);`
  resolves the constructor by explicit argument count (so `P()` and
  `P(int)` coexist), and `P b;` calls a zero-argument constructor when
  present.  Destructors run automatically at block exit, at `return`
  (after evaluating the return value), and at function fallthrough, in
  reverse declaration order and per lexical block; `new P(args)`,
  `new P` (default ctor) and scalar `delete p` call constructor and
  destructor.  Member objects of class type are default-constructed
  implicitly when not listed in the constructor initializer list, and
  destroyed in reverse declaration order when the enclosing destructor
  exits.  Copy constructors, copy-initialization (`P b = a;`, `P b(a);`,
  `P b{a};`), `operator=` (including chained assignment and returning
  `*this`), constructor initializer lists (`: m(expr)`, `: m{expr}`),
  constant default member initializers (`int x = 5;`), and braced
  list-initialization (`P p{7}`, `P p = {7}`, `S s{1,2}`, `int x{5}`)
  are supported.  Overloads resolve by explicit argument types as well as
  arity for constructors, methods and free functions (exact, same-ABI,
  scalar standard and conversion-operator sequences are ranked; implicit
  conversion constructors carry a constant user rank, and distinct tied
  signatures report `!C0061`).  All of these are gated by
  `tools/ncc_cpp_ctor_gate.sh` and `tools/ncc_cpp_iso_gate.sh` (oracle +
  native x86-64).

- **Global/static objects, arrays and late member visibility**
  (`tools/ncc_cpp_iso_gate.sh`): file-scope objects (scalars, class
  objects, and class arrays) run constructors in declaration order during
  the startup pass and destructors in reverse order at normal program exit
  and `exit()` (`_Exit`/`abort` skip teardown).  Function-local static
  objects construct once under a zero-initialised guard word and register
  conditional destruction at exit.  Inline methods/constructors/destructors
  defined inside a class body are deferred until the class closes (two-pass
  signature registration then body emission), so inline bodies see data
  members and methods declared later in the class and prototypes defined
  out of line.  `operator=` uses a synthesized `asgn` method name; inline
  overloaded methods and free functions get distinct symbols and are
  matched by parameter types.  Static data members are supported
  (`tools/ncc_cpp_static_gate.sh`): in-class declarations with inline
  initializers, out-of-line initializers (`int C::x = 0;`), qualified
  `C::x`, bare method access, `obj.x` / `ptr->x`, and private/protected
  access enforcement; storage lives in the global region (zeroed at
  startup, then initializer emitted in declaration order).

  Static member functions are also supported (inline and out-of-line,
  overloaded by arity/types, callable via `C::f()`, `obj.f()`, `ptr->f()`
  and unqualified inside members; no hidden `this`, private/protected
  access enforced).  Implicitly generated default constructors and
  destructors (`tools/ncc_cpp_implicit_gate.sh`) construct members in
  declaration order and destroy them in reverse order, recursively through
  nested class members and member arrays, for local objects, globals, static
  locals, and classes that also define user constructors/destructors; scalar
  default member initializers are applied at each level.  Default member
  initializers accept arbitrary scalar/pointer expressions and braced
  forms (`{}`, `{expr}`, `= {expr}`; `tools/ncc_cpp_definit_gate.sh`),
  including function calls, globals, earlier-member references, nested
  class members, local/global arrays and user constructors; evaluation
  happens in declaration order each time an object is constructed.
  Class-typed members support braced constructor initializers
  (`B b{args...}`, `B b = {args...}`), direct constructor-expression
  defaults (`B b = B(args...)`, `B b = B{args...}`), and copy-initialization
  from existing class expressions (`B b = existing`, using a user copy
  constructor when present or an aggregate copy otherwise) without double
  construction; conversion constructors, templates, full member function
  pointer completeness and the standard library remain for later slices.  Local/global static objects use a simple guard (not
  thread-safe).
- **Access control and class-scope lookup**
  (`tools/ncc_cpp_access_gate.sh`): `class` defaults to private and
  `struct`/`union` to public; `public:`/`private:`/`protected:` labels are
  recorded per member symbol and per method symbol (in-class prototypes,
  inline definitions and out-of-line definitions).  Private/protected
  data and methods are rejected outside their own class with error 88
  (`!C0058`) — from `main`, free functions, other classes, and from
  outside callers of out-of-line definitions; same-class access through
  another object (`o->b`) and calls from the class's own methods are
  allowed.  Unqualified lookup order is now: block scope (locals/
  parameters) → class scope (bare members/methods) → file scope
  (variables, functions, builtins), so members and methods shadow
  globals while a parameter/local shadows a member.
- **Friends** (`tools/ncc_cpp_friend_gate.sh`): `friend class/struct B;`
  and `friend Ret f(args);` declarations grant the named class or free
  function access to the granting class's private/protected data members,
  member and static methods, static data members and constructors.
  Non-friends are still rejected with error 88 (`!C0058`).  Friend
  function declarations register ordinary prototypes, and inline friend
  function definitions (`friend Ret f(args) { ... }`) are parsed and
  replayed after the class completes so they can access private members and
  methods declared later in the class.  Friend templates remain
  unsupported.
- **Alternative operator tokens and cast spellings**
  (`tools/ncc_cpp_ops_gate.sh`): `and or not not_eq bitand bitor xor compl`
  are lexer-level aliases of the corresponding punctuators, and
  `static_cast<T>(e)`, `reinterpret_cast<T>(e)`, `const_cast<T>(e)` and
  non-polymorphic `dynamic_cast<T>(e)` lower to the existing C cast path.
  `dynamic_cast<T*>(e)` between polymorphic classes
  (`tools/ncc_cpp_dyncast_gate.sh`) performs a runtime hierarchy check using
  the object's vtable id and parent polymorphic base ids, returning the
  source pointer on success or null on mismatch/null input, including
  classes whose vptr is not at offset 0; inaccessible static upcast paths
  are rejected with `!C0058`.  Gated on the C oracle and native x86-64.
  Limits: casts involving polymorphic multiple inheritance remain unsupported
  (`dynamic_cast<T&>` is covered by `tools/ncc_cpp_dyncast2_gate.sh`).

## Next slices (in order)

1. **Class semantics**: polymorphic/virtual multiple inheritance,
   `std::bad_typeid`/exceptions, remaining operator-overload forms (joint
   member/free overload ranking, full built-in-vs-overloaded candidate ranking
   and operator conversion-operator combinations), conversion-ranking edge
   cases, and temporary-cleanup edge cases.
2. **Name mangling + overloads**: a deterministic Itanium-style subset for
   free functions and methods (current mangling is enough for intra-TU
   overloading; `extern "C"` stays unmangled).
3. **Templates**: function and class templates, one-level instantiation and
   specialization; variadic templates last.
4. **Runtime**: thread-safe guards, `std::terminate`, no-exception build,
   RTTI policy.
5. **STL subset** and the `llamanan` model port.

## Rules

- The compiler and runtime stay raw NaN16; no host C++ compiler in the product
  path.
- Every slice needs a gate that compiles and runs on the C oracle and at least
  one native core; no C++ feature is claimed before it passes the same guest
  on x86-64.
- Keep `extern "C"` byte-compatible with the existing C ABI; do not link
  C++-mangled and C objects until the ABI gate covers both.
