import "package:flutter_test/flutter_test.dart";
import "package:takion/src/domain/common/string_extensions.dart";

void main() {
  test("a cover without a picture shows a number or initials", () {
    expect(coverLabel("Absolute Batman #12"), "#12");
    expect(coverLabel("Absolute Batman"), "AB");
    expect(initials("Élodie"), isNot(contains("?")));
  });

  test("a name without letters leaves the cover empty", () {
    expect(initials(""), "");
    expect(initials("   "), "");
    expect(coverLabel(""), "");
  });
}
