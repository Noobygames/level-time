package main

import "testing"

func TestFlavorWanted(t *testing.T) {
	cases := []struct {
		list, name string
		want       bool
	}{
		{"", "_retail_", true},
		{"classic_era", "_classic_", false},
		{"classic_era", "_classic_era_", true},
		{"_retail_, classic_era", "_classic_era_", true},
	}
	for _, c := range cases {
		if got := flavorWanted(c.list, c.name); got != c.want {
			t.Errorf("flavorWanted(%q, %q) = %v", c.list, c.name, got)
		}
	}
}
