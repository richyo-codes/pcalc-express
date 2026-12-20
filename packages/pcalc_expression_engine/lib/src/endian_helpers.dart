// Calculator extensions, not imported libc functions. The Clang backend uses a
// selected expression target, independent of the machine running pcalc.
// Bind names through C++ lexical scope; never rewrite calls or their arguments.
const endianHelperPrelude = r'''
struct PcalcBytes { uint8_t first, second; };
constexpr bool pcalcLittle = __builtin_bit_cast(PcalcBytes, uint16_t(1)).first == 1;
constexpr auto bswap16 = [](auto value) constexpr -> uint16_t {
  static_assert(__is_integral(decltype(value)), "endian helpers require an integer");
  uint16_t x = static_cast<uint16_t>(value);
  return static_cast<uint16_t>((x >> 8) | (x << 8));
};
constexpr auto bswap32 = [](auto value) constexpr -> uint32_t {
  static_assert(__is_integral(decltype(value)), "endian helpers require an integer");
  uint32_t x = static_cast<uint32_t>(value);
  return ((x & 0xffu) << 24) | ((x & 0xff00u) << 8) |
         ((x >> 8) & 0xff00u) | ((x >> 24) & 0xffu);
};
constexpr auto bswap64 = [](auto value) constexpr -> uint64_t {
  static_assert(__is_integral(decltype(value)), "endian helpers require an integer");
  uint64_t x = static_cast<uint64_t>(value), result = 0;
  for (int i = 0; i < 8; ++i) { result = (result << 8) | (x & 0xffu); x >>= 8; }
  return result;
};
constexpr auto narrow16 = [](auto value) constexpr -> uint16_t {
  static_assert(__is_integral(decltype(value)), "endian helpers require an integer");
  return static_cast<uint16_t>(value);
};
constexpr auto narrow32 = [](auto value) constexpr -> uint32_t {
  static_assert(__is_integral(decltype(value)), "endian helpers require an integer");
  return static_cast<uint32_t>(value);
};
constexpr auto narrow64 = [](auto value) constexpr -> uint64_t {
  static_assert(__is_integral(decltype(value)), "endian helpers require an integer");
  return static_cast<uint64_t>(value);
};
constexpr auto htobe16 = [=](auto x) constexpr {
  return pcalcLittle ? bswap16(x) : narrow16(x);
};
constexpr auto be16toh = htobe16;
constexpr auto htole16 = [=](auto x) constexpr {
  return !pcalcLittle ? bswap16(x) : narrow16(x);
};
constexpr auto le16toh = htole16;
constexpr auto htobe32 = [=](auto x) constexpr {
  return pcalcLittle ? bswap32(x) : narrow32(x);
};
constexpr auto be32toh = htobe32;
constexpr auto htole32 = [=](auto x) constexpr {
  return !pcalcLittle ? bswap32(x) : narrow32(x);
};
constexpr auto le32toh = htole32;
constexpr auto htobe64 = [=](auto x) constexpr {
  return pcalcLittle ? bswap64(x) : narrow64(x);
};
constexpr auto be64toh = htobe64;
constexpr auto htole64 = [=](auto x) constexpr {
  return !pcalcLittle ? bswap64(x) : narrow64(x);
};
constexpr auto le64toh = htole64;
constexpr auto htons = htobe16, ntohs = htobe16;
constexpr auto htonl = htobe32, ntohl = htobe32;
''';

final _helperName = RegExp(
  r'\b(?:bswap(?:16|32|64)|htons|ntohs|htonl|ntohl|'
  r'hto(?:le|be)(?:16|32|64)|(?:le|be)(?:16|32|64)toh)\b',
);

bool usesEndianHelpers(String input) => _helperName.hasMatch(input);

String withEndianHelpers(String input) =>
    '[] {\n$endianHelperPrelude\nreturn (\n$input\n);\n}()';
