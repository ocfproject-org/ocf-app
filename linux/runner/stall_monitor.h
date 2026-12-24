// SPDX-License-Identifier: Apache-2.0
#ifndef OCF_LINUX_STALL_MONITOR_H_
#define OCF_LINUX_STALL_MONITOR_H_

enum class OcfPulse { kGtk, kDart, kFrame, kInput };
void ocf_stall_start();
void ocf_stall_consent(bool enabled);
void ocf_stall_pulse(OcfPulse pulse);
void ocf_stall_stop();

#endif
