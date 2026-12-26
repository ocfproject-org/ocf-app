// SPDX-License-Identifier: Apache-2.0

const ocfAppName = (bool.fromEnvironment('OCF_STORE_BUILD') ||
    bool.fromEnvironment('OCF_APPLE_PRODUCTION'))
    ? 'Open Consciousness Functions'
    : 'OCF Preview';
