// Copyright 2021 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//x:build unix || js || wasip1

module version

import os
import syscall

let signals_to_ignore = ([os::Signal]) { os::interrupt, syscall::SIGQUIT }
