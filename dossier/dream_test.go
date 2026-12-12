package main

import (
	"bytes"
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
	"time"
)

func TestDream(t *testing.T) {
	dir := t.TempDir()
	now := time.Now()
	path := filepath.Join(dir, "memory.json")
	records := []entry{
		{ID: 1, Date: now, State: "reviewed", Text: "Retry is safe", Source: "build 1"},
		{ID: 2, Date: now, State: "pending", Text: "Retry is safe", Source: "build 2"},
		{ID: 3, Date: now, State: "pending", Text: "Retry duplicates writes", Source: "build 2"},
		{ID: 4, Date: now.Add(-pendingLifetime), State: "pending", Text: "expired"},
		{ID: 5, Date: now, State: "retired", Text: "obsolete"},
		{ID: 6, Date: now, State: "superseded", Text: "old"},
	}
	if err := save(path, records); err != nil {
		t.Fatal(err)
	}
	before, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	var first bytes.Buffer
	for i := 0; i < 2; i++ {
		var out bytes.Buffer
		if err := run(dir, []string{"dream"}, now, &out); err != nil {
			t.Fatal(err)
		}
		if i == 0 {
			first.Write(out.Bytes())
		} else if !bytes.Equal(first.Bytes(), out.Bytes()) {
			t.Fatal("unstable review")
		}
	}
	after, err := os.ReadFile(path)
	if err != nil || !bytes.Equal(before, after) {
		t.Fatal("dream changed history")
	}
	var report struct {
		Groups [][]entry `json:"groups"`
	}
	if err := json.Unmarshal(first.Bytes(), &report); err != nil {
		t.Fatal(err)
	}
	g := report.Groups
	if len(g) != 2 || len(g[0]) != 1 || g[0][0].ID != 3 || len(g[1]) != 2 || g[1][0].ID != 2 || g[1][1].ID != 1 {
		t.Fatalf("lost conflict, provenance or filtering: %v", g)
	}
}
