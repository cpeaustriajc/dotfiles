package main

import (
	"bytes"
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestLifecycle(t *testing.T) {
	d := t.TempDir()
	now := time.Unix(0, 0)
	do := func(args ...string) string {
		t.Helper()
		var b bytes.Buffer
		if err := run(d, args, now, &b); err != nil {
			t.Fatal(err)
		}
		return b.String()
	}
	do("observe", "run1", "cache stale")
	if do("observe", "run1", "cache stale") != "1\n" || do("recall", "cache") != "" {
		t.Fatal("duplicate or leaked observation")
	}
	do("observe", "run2", "cache failed")
	if run(d, []string{"consolidate", "1,999", "check", "bad"}, now, &bytes.Buffer{}) == nil || strings.Count(do("review"), "pending") != 2 {
		t.Fatal("partial update")
	}
	do("consolidate", "1,2", "test", "Cache key ignores lock")
	if do("review") != "" || !strings.Contains(do("recall", "CACHE"), `"parents":[1,2]`) {
		t.Fatal("review")
	}
	do("consolidate", "3", "fix", "Cache now tracks lock")
	if do("recall", "ignores") != "" || do("recall", "tracks") == "" {
		t.Fatal("stale")
	}
	do("retire", "4")
	do("observe", "run3", "temporary")
	now = now.Add(30 * 24 * time.Hour)
	if do("review") != "" || do("recall", "cache") != "" || !strings.Contains(do("history"), "expired") {
		t.Fatal("expiry")
	}
}
func TestCorruptStore(t *testing.T) {
	d := t.TempDir()
	p := filepath.Join(d, "memory.json")
	if err := os.WriteFile(p, []byte("{"), 0600); err != nil {
		t.Fatal(err)
	}
	if run(d, []string{"observe", "a", "b"}, time.Now(), &bytes.Buffer{}) == nil {
		t.Fatal("accepted corruption")
	}
	if b, _ := os.ReadFile(p); string(b) != "{" {
		t.Fatal("overwrote data")
	}
}
func TestHook(t *testing.T) {
	for _, k := range []string{"claude", "codex", "agy"} {
		var b bytes.Buffer
		if err := hook(&b, k); err != nil {
			t.Fatal(err)
		}
		var out struct {
			Hook  struct{ HookEventName, AdditionalContext string } `json:"hookSpecificOutput"`
			Steps []struct {
				SystemMessage struct{ SystemMessage string }
			} `json:"injectSteps"`
		}
		if err := json.Unmarshal(b.Bytes(), &out); err != nil {
			t.Fatal(err)
		}
		if k == "agy" {
			if len(out.Steps) != 1 || out.Steps[0].SystemMessage.SystemMessage != reminder {
				t.Fatal(k)
			}
		} else if out.Hook.HookEventName != "SessionStart" || out.Hook.AdditionalContext != reminder {
			t.Fatal(k)
		}
	}
}

func TestRecallDoesNotCreateStore(t *testing.T) {
	dir := filepath.Join(t.TempDir(), "absent")
	if err := run(dir, []string{"recall", "cache"}, time.Now(), &bytes.Buffer{}); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(dir); !os.IsNotExist(err) {
		t.Fatal("read created state")
	}
}

func TestRecallLimit(t *testing.T) {
	dir := t.TempDir()
	now := time.Now()
	for _, source := range []string{"one", "two", "three", "four", "five", "six"} {
		var id bytes.Buffer
		if err := run(dir, []string{"observe", source, "example"}, now, &id); err != nil {
			t.Fatal(err)
		}
		if err := run(dir, []string{"consolidate", strings.TrimSpace(id.String()), source, "reviewed example"}, now, &bytes.Buffer{}); err != nil {
			t.Fatal(err)
		}
	}
	var results bytes.Buffer
	if err := run(dir, []string{"recall", "example"}, now, &results); err != nil {
		t.Fatal(err)
	}
	decoder := json.NewDecoder(&results)
	for _, want := range []string{"six", "five", "four", "three", "two"} {
		var got entry
		if err := decoder.Decode(&got); err != nil || got.Source != want {
			t.Fatalf("want %s, got %s (%v)", want, got.Source, err)
		}
	}
	if decoder.More() {
		t.Fatal("unexpected older result")
	}
}
