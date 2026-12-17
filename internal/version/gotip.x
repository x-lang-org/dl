// Copyright 2018 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

module version

import fmt
import log
import os
import os.exec
import path.filepath
import regexp
import runtime
import strconv

// RunTip runs the "go" tool from the development tree.
// It force sets GOTOOLCHAIN=auto to avoid the GOTOOLCHAIN value from go env -w interfere.
// Users can override this behavior by setting GOTOOLCHAIN in their environment var setting.
export function run_tip() {
    log::set_flags(0)
    let (mutable root, mutable err) = goroot("gotip")
    if err != nil {
        log::fatalf("gotip: %v", err)
    }
    if (os::args.length() > 1) and (os::args[1] == "download") {
        when os::args.length() is {
            2 => {
                {
                    let mutable err_1 = install_tip(root, "")
                    if err_1 != nil {
                        log::fatalf("gotip: %v", err_1)
                    }
                }
            }
            3 => {
                {
                    let mutable err_2 = install_tip(root, os::args[2])
                    if err_2 != nil {
                        log::fatalf("gotip: %v", err_2)
                    }
                }
            }
            _ => {
                log::fatalf("gotip: usage: gotip download [CL number | branch name]")
            }
        }
        log::printf("Success. You may now run 'gotip'!")
        os::exit(0)
    }
    let mutable gobin = filepath::join(root, "bin", "go" + exe())
    {
        let (_, mutable err_3) = os::stat(gobin)
        if err_3 != nil {
            log::fatalf("gotip: not downloaded. Run 'gotip download' to install to %v", root)
        }
    }
    let mutable gotoolchain = ""
    {
        let (_, mutable ok) = os::lookup_env("GOTOOLCHAIN")
        if not ok {
            gotoolchain = "auto"
        }
    }
    run_go(root, gotoolchain)
}

function install_tip(mutable root: string, mutable target: string) -> Error {
    let mutable git = function(mutable args: [string]...) -> Error {
        let mutable cmd = exec::command("git", args...)
        cmd.stdin = os::stdin
        cmd.stdout = os::stdout
        cmd.stderr = os::stderr
        cmd.dir = root
        cmd.env = dedup_env(CASE_INSENSITIVE_ENV, os::environ().appending("PWD=" + cmd.dir))
        return cmd.run()
    }
    let mutable git_output = function(mutable args_1: [string]...) -> ([byte], Error) {
        let mutable cmd_1 = exec::command("git", args_1...)
        cmd_1.dir = root
        cmd_1.env = dedup_env(CASE_INSENSITIVE_ENV, os::environ().appending("PWD=" + cmd_1.dir))
        return cmd_1.output()
    }
    {
        let (_, mutable err) = os::stat(filepath::join(root, ".git"))
        if err != nil {
            {
                let mutable err_1 = os::mkdir_all(root, 0755)
                if err_1 != nil {
                    return fmt::errorf("failed to create repository: %v", err_1)
                }
            }
            {
                let mutable err_2 = git("clone", "--origin=origin", "--depth=1", "https://go.googlesource.com/go", root)
                if err_2 != nil {
                    return fmt::errorf("failed to clone git repository: %v", err_2)
                }
            }
        }
    }
    {
        let (mutable n, _) = strconv::atoi(target)
        if (n >= 1) and (strconv::itoa(n) == target) {
            fmt::fprintf(os::stderr, "This will download and execute code from golang.org/cl/%s, continue? [y/n] ", target)
            let mutable answer: string = ""
            {
                fmt::scanln(&answer)
                if answer != "y" {
                    return fmt::errorf("interrupted")
                }
            }
            let (mutable refs, mutable err_3) = git_output("ls-remote")
            if err_3 != nil {
                return fmt::errorf("failed to list remotes: %v", err_3)
            }
            let mutable r = regexp::must_compile(("refs/changes/\\d\\d/" + target) + "/(\\d+)")
            let mutable match = r.find_all_string_submatch((refs as string), -1)
            if match == nil {
                return fmt::errorf("CL %v not found", target)
            }
            let mutable ref: string = ""
            let mutable patch_set: integer = 0
            for m in match {
                let (mutable ps, _) = strconv::atoi(m[1])
                if ps > patch_set {
                    patch_set = ps
                    ref = m[0]
                }
            }
            log::printf("Fetching CL %v, Patch Set %v...", target, patch_set)
            {
                let mutable err_4 = git("fetch", "origin", ref)
                if err_4 != nil {
                    return fmt::errorf("failed to fetch %s: %v", ref, err_4)
                }
            }
        } else if target != "" {
            log::printf("Fetching branch %v...", target)
            let mutable ref_1 = "refs/heads/" + target
            {
                let mutable err_5 = git("fetch", "origin", ref_1)
                if err_5 != nil {
                    return fmt::errorf("failed to fetch %s: %v", ref_1, err_5)
                }
            }
        } else {
            log::printf("Updating the go development tree...")
            {
                let mutable err_6 = git("fetch", "origin", "master")
                if err_6 != nil {
                    return fmt::errorf("failed to fetch git repository updates: %v", err_6)
                }
            }
        }
    }
    {
        let mutable err_7 = git("-c", "advice.detachedHead=false", "checkout", "FETCH_HEAD")
        if err_7 != nil {
            return fmt::errorf("failed to checkout git repository: %v", err_7)
        }
    }
    {
        let mutable err_8 = git("clean", "-i", "-d")
        if err_8 != nil {
            return fmt::errorf("failed to cleanup git repository: %v", err_8)
        }
    }
    {
        let mutable err_9 = git("clean", "-q", "-f", "-d", "-X")
        if err_9 != nil {
            return fmt::errorf("failed to cleanup git repository: %v", err_9)
        }
    }
    let mutable cmd_2 = exec::command(filepath::join(root, "src", make_script()))
    cmd_2.stdout = os::stdout
    cmd_2.stderr = os::stderr
    cmd_2.dir = filepath::join(root, "src")
    let mutable new_path = filepath::join(root, "bin")
    {
        let mutable p = os::getenv("PATH")
        if p != "" {
            new_path += (filepath::LIST_SEPARATOR as string) + p
        }
    }
    cmd_2.env = dedup_env(CASE_INSENSITIVE_ENV, os::environ().appending("PATH=" + new_path).appending("PWD=" + cmd_2.dir))
    {
        let mutable err_10 = cmd_2.run()
        if err_10 != nil {
            return fmt::errorf("failed to build go: %v", err_10)
        }
    }
    return nil
}

function make_script() -> string {
    when runtime::GOOS is {
        "plan9" => {
            return "make.rc"
        }
        "windows" => {
            return "make.bat"
        }
        _ => {
            return "make.bash"
        }
    }
}
