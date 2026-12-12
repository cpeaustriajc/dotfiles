package main

import (
	"encoding/json"
	"io"
)

// Similar wording can reverse a claim. Only group identical text automatically.
func dream(entries []entry, w io.Writer) error {
	groups := make([][]entry, 0)
	index := make(map[string]int)
	for i := len(entries) - 1; i >= 0; i-- {
		e := entries[i]
		if !e.active() {
			continue
		}
		n, ok := index[e.Text]
		if !ok {
			n = len(groups)
			index[e.Text] = n
			groups = append(groups, nil)
		}
		groups[n] = append(groups[n], e)
	}
	return json.NewEncoder(w).Encode(struct {
		Groups [][]entry `json:"groups"`
	}{groups})
}
