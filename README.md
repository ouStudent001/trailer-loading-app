# HGV Trailer Loading & LIFO Pallet Allocation App

A cross-platform mobile application built in **Flutter** and **Dart** with local **SQLite** persistence to manage Last-In, First-Out (LIFO) trailer bay allocation and undelivered-pallet tracking in multi-drop commercial haulage.

## Problem Solved
In multi-drop pallet distribution networks, consignments must be loaded in strict reverse delivery order across trailer zones (Bulkhead, Belly, and Tail; Driver and Passenger sides). Misplaced pallets or unrecorded failed deliveries cause costly yard re-handling and compliance delays.

## Core Features
- **LIFO Bay Mapping:** Visualises trailer load placement by zone and side to support reverse-order multi-drop sequencing.
- **Exception & Undelivered Tracking:** Logs refused or undelivered consignments and supports rapid load redistribution across active runs.
- **Offline-First Local Storage:** Uses SQLite relational tables for deterministic state persistence in depots and yards without reliable mobile signal.

## Tech Stack & Engineering Approach
- **Framework & Language:** Flutter, Dart (Visual Studio Code)
- **Database:** SQLite
- **Workflow:** Designed around real-world UK commercial transport operational rules and built through specification-driven AI-assisted development.

## Acknowledgements
Developed using specification-driven AI-assisted workflows in Visual Studio Code, with architectural guidance and code review from [Neil Avent](https://www.linkedin.com/in/neil-avent-a92854b1/), CTO at FleetCheck.
