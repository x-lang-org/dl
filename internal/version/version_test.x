// Copyright 2019 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

module version

import bytes
import fmt
import reflect
import strings
import testing

export function test_dedup_env(mutable t: &testing::T) {
    let mutable tests = ([struct { no_case: boolean, in: [string], want: [string] }]) { struct { no_case: boolean, in: [string], want: [string] } { no_case: true, in: ([string]) { "k1=v1", "k2=v2", "K1=v3" }, want: ([string]) { "K1=v3", "k2=v2" } }, struct { no_case: boolean, in: [string], want: [string] } { no_case: false, in: ([string]) { "k1=v1", "K1=V2", "k1=v3" }, want: ([string]) { "k1=v3", "K1=V2" } } }
    for tt in tests {
        let mutable got = dedup_env(tt.no_case, tt.in)
        if not reflect::deep_equal(got, tt.want) {
            t.errorf("Dedup(%v, %q) = %q; want %q", tt.no_case, tt.in, got, tt.want)
        }
    }
}

export function test_formatted(mutable t: &testing::T) {
    let mutable total: int64 = 1
    let mutable buff = &bytes::Buffer {}
    let mutable units = ([string]) { "B", "KB", "MB" }
    {
        let mutable i = 1
        while i < 4 {
            let mutable pw = &ProgressWriter { w: nil, total: total, formatted: true, output: buff }
            pw.update()
            total *= 1024
            let mutable expected = fmt::sprintf("%d %s", 1, units[i - 1])
            if not strings::contains(buff.string(), expected) {
                t.errorf("expected: %s received: %s", expected, buff.string())
            }
            i += 1
        }
    }
}

export function test_un_formatted(mutable t: &testing::T) {
    let mutable total: int64 = 1
    let mutable buff = &bytes::Buffer {}
    {
        let mutable i = 1
        while i < 4 {
            let mutable pw = &ProgressWriter { w: nil, total: total, formatted: false, output: buff }
            pw.update()
            let mutable expected = fmt::sprintf("%d bytes", total)
            if not strings::contains(buff.string(), expected) {
                t.errorf("expected: %s received: %s", expected, buff.string())
            }
            total *= 1024
            i += 1
        }
    }
}

export function test_compute_env(mutable t: &testing::T) {
    let mutable tests = ([struct { name: string, base_env: [string], gotoolchain: string, want_contain: string, want_absent: string }]) { struct { name: string, base_env: [string], gotoolchain: string, want_contain: string, want_absent: string } { name: "not set, should use default", base_env: ([string])::with_length(0), gotoolchain: "auto", want_contain: "GOTOOLCHAIN=auto" }, struct { name: string, base_env: [string], gotoolchain: string, want_contain: string, want_absent: string } { name: "already set, should override", base_env: ([string]) { "GOTOOLCHAIN=user-value" }, gotoolchain: "auto", want_contain: "GOTOOLCHAIN=auto", want_absent: "GOTOOLCHAIN=user-value" }, struct { name: string, base_env: [string], gotoolchain: string, want_contain: string, want_absent: string } { name: "gotoolchain empty, should not add", base_env: ([string])::with_length(0), gotoolchain: "", want_absent: "GOTOOLCHAIN=" } }
    for tt in tests {
        t.run(tt.name, function(mutable t_1: &testing::T) {
            let mutable env = compute_env("/tmp/goroot", tt.gotoolchain, tt.base_env)
            let mutable found_contain = false
            let mutable found_absent = false
            for e in env {
                if (tt.want_contain != "") and (e == tt.want_contain) {
                    found_contain = true
                }
                if (tt.want_absent != "") and (e == tt.want_absent) {
                    found_absent = true
                }
            }
            if (tt.want_contain != "") and not found_contain {
                t_1.errorf("expected env to contain %q, but it didn't. Env: %v", tt.want_contain, env)
            }
            if (tt.want_absent != "") and found_absent {
                t_1.errorf("expected env to NOT contain %q, but it did. Env: %v", tt.want_absent, env)
            }
        })
    }
}
