# flymake-kubeconform

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](https://www.gnu.org/licenses/gpl-3.0)
[![Emacs](https://img.shields.io/badge/Emacs-28.1+-purple.svg)](https://www.gnu.org/software/emacs/)
[![Linux](https://img.shields.io/badge/OS-Linux-blue.svg)]()
[![Kubernetes](https://img.shields.io/badge/Kubernetes-Manifests-blue.svg)]()

A Flymake backend for Emacs that provides real-time validation of Kubernetes manifests using [kubeconform](https://github.com/yannh/kubeconform).

## Objective and Scope

`flymake-kubeconform` is designed to integrate the `kubeconform` CLI tool directly into the Emacs Flymake ecosystem. It operates asynchronously, sending the current buffer's content via standard input to the backend, parsing the resulting JSON output, and mapping the structural JSON Paths back to exact buffer positions (lines) using text-based heuristics.

### Expected Results and Limitations

This package acts strictly as a bridge. The accuracy, strictness, and scope of the validation depend entirely on the `kubeconform` backend and the OpenAPI schemas it consumes. 

Please note that if certain structural anomalies are not flagged as errors—for instance, the omission of the typically required `image:` key within a container specification—this is a direct reflection of the underlying Kubernetes JSON schemas used by the backend, rather than a limitation of this Emacs package.

## How it Works
To better understand the package's internal mechanics and how it bridges the gap between Emacs and the CLI tool, refer to the diagrams below.

### High-Level Architecture

The architecture relies on Emacs' asynchronous process API to prevent UI blocking. It pipes the buffer content to `kubeconform` and parses the JSON response natively.

![Architecture Diagram](assets/img/architecture.svg)

### Position Mapping Algorithm

Since `kubeconform` returns structural JSON Paths rather than exact line numbers, the package uses a set of text-based heuristics to map these paths back to the correct buffer positions.

![Algorithm Block Diagram](assets/img/algorithm-blocks.svg)

## Prerequisites

### 1. Emacs
Requires Emacs 28.1 or higher (due to native JSON parsing and asynchronous process API requirements).

### 2. Kubeconform
The `kubeconform` executable must be installed and available in your system's `PATH` (or explicitly configured in Emacs).

To install it via Go:

```bash
go install github.com/yannh/kubeconform/cmd/kubeconform@latest
echo "export PATH=\$PATH:\$(go env GOPATH)/bin" >> ~/.bashrc
```

## Installation

Since this package is not currently available on ELPA/MELPA, you can install it manually by placing the `flymake-kubeconform.el` file in your Emacs configuration directory (e.g., `~/.emacs.d/lisp/`).

Add the following to your `init.el` or `.emacs`:

```elisp
;; Add the directory to your load-path
(add-to-list 'load-path (expand-file-name "~/.emacs.d/lisp/"))

;; Require the package
(require 'flymake-kubeconform)
```

## Usage

Open any Kubernetes YAML manifest and invoke the setup function interactively:

`M-x flymake-kubeconform-setup`

This will inject the backend into the current buffer and trigger an immediate Flymake check.

## Configuration

You can customize the behavior of the package using standard Emacs customization variables.

### Setting the Kubernetes Version

By default, `kubeconform` validates against its default Kubernetes version (usually the master branch). To validate against a specific version of Kubernetes, set the following variable:

```elisp
(setq flymake-kubeconform-kubernetes-version "1.28.0")
```

### Customizing the Executable Path

If `kubeconform` is not in your global `PATH`, you can specify its exact location:

```elisp
(setq flymake-kubeconform-executable "~/go/bin/kubeconform")
```

### Additional Arguments

By default, the package passes the `-strict` flag to disallow additional properties not present in the schema. You can modify this behavior:

```elisp
;; Default value
(setq flymake-kubeconform-args '("-strict"))
```
