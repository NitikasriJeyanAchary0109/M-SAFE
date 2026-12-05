# SIH Problem Statement 25182 — M-SAFE

- **Problem Statement ID:** 25182
- **Problem Statement Title:** Smart PPE Compliance Monitoring and Reporting System for Underground Coal Mines
- **Organization:** Ministry of Coal (MoC)
- **Department:** Central Mine Planning & Design Institute Limited (CMPDI)
- **Category:** Hardware
- **Theme:** Smart Automation
- **Software Solution Name:** **M-SAFE** (*Mining Safety Automation and Field Evaluation*)

---

## Background

Ensuring that mine workers wear appropriate Personal Protective Equipment (PPE) before entering hazardous underground environments is a critical safety requirement in coal mining operations. Despite existing manual checks, inconsistencies in compliance and lack of real-time monitoring often lead to increased vulnerability to accidents and legal non-compliance. A digitally enabled, automated system for PPE verification can significantly improve mine safety standards and accountability, while reducing human error.

---

## Description

The problem envisages the development of a smart, automated system to check whether each worker is equipped with all mandatory PPE, such as:
- Helmet
- Cap lamp
- Safety boots
- Reflective vest
- Gas detector
- Self-rescuer

before entering underground coal mines. The solution must ensure real-time verification of PPE using technologies such as computer vision (AI-based cameras), RFID/NFC tags, or wearable sensors, integrated at access points to the mine.

The system should be able to detect missing PPE, issue audio-visual alerts, and optionally deny entry to the non-compliant worker. It must also record individual worker-wise PPE compliance data to generate daily/monthly reports, analyze safety trends, and identify repeat offenders or regular safety practitioners. The platform should support dashboards for mine management and include notification modules (e.g., SMS/email/app-based alerts) to flag issues or appreciate safety champions.

---

## Expected Solution

A mobile- and web-based platform integrated with a hardware interface (RFID/NFC/computer vision) for:
- AI/Computer Vision and/or RFID-based PPE detection at mine entry gates.
- Face detection + PPE compliance validation in one scan.
- Time-stamped, geo-tagged entry compliance logs.
- Web and mobile dashboards for different user roles.
- Alerting system for non-compliance and automated compliance reports.
- Predictive analytics for identifying at-risk workers and rewarding best practices.
- Offline operability and syncing capability.
- Integration with attendance and mine safety systems.

> **Non-Functional Mandate:** The solution must be scalable, offline-operable with sync options, and built with data privacy and security in mind.
