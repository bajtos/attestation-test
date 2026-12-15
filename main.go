// A stand-in for the node binary: it prints the commit it was built from.
package main

import "fmt"

// Set by the build with -ldflags "-X main.commit=<sha>".
var commit = "unknown"

func main() {
	fmt.Println(message())
}

func message() string {
	return "built on another branch from " + commit
}
