package catalog

import (
	"strings"
	"testing"
)

func TestClipCutsOnACharacterBoundary(t *testing.T) {
	for _, tc := range []struct{ name, in, want string }{
		{"kort", " Pilot ", "Pilot"},
		{"precies", "abcde", "abcde"},
		{"meerbyte blijft heel", "ééééééé", "ééééé"},
		{"accent niet los", "abcde\u0301fg", "abcd"},
		{"huidskleur niet los", "abcd👍\U0001F3FDxyz", "abcd"},
		{"samengestelde emoji niet los", "abc👩\u200d🚀xyz", "abc"},
		{"spatie op de snede", "abcd efg", "abcd"},
		{"nul en kapotte bytes", "a\x00b\xffc", "abc"},
	} {
		if got := clip(tc.in, 5); got != tc.want {
			t.Errorf("%s: %q, verwacht %q", tc.name, got, tc.want)
		}
	}
	if got := clip(strings.Repeat("\u0301", 9), 5); len([]rune(got)) != 5 {
		t.Errorf("losse accenten: %q", got)
	}
}
