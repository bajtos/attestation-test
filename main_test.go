package main

import "testing"

func TestMessageNamesTheCommit(t *testing.T) {
	commit = "abc123"
	if got, want := message(), "attestation-test built from abc123"; got != want {
		t.Errorf("message() = %q, want %q", got, want)
	}
}
