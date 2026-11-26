# TU Dresden LaTeX Template Collection

This repository provides pre-configured LaTeX templates for academic works at TU Dresden. It supports both the **new Corporate Design (CD 2023+)** based on [`tudcd-scr`](https://github.com/tud-cd/tudcd-scr) and the **classic Corporate Design** (`tudscr`).

Both templates are optimized to be compiled using **LuaLaTeX**.

---

## 1. Prerequisites & Installation

To build the class files and compile the documents, you need a TeX distribution and build tools installed on your system.

### A. TeX Distribution (TeX Live 2023 or newer)

A full TeX installation is recommended to ensure all Noto fonts, `expl3`, and `l3build` packages are available.

* **Fedora:**
  ```bash
  sudo dnf check-update
  sudo dnf install texlive-scheme-full make

* **Ubuntu:**
  ```bash
  sudo apt update
  sudo apt install texlive-full build-essential
