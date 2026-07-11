--------------------------------------------------------------------------------
-- upgrade_10.sql — Enforce 2FA for companies that require it.
-- KLB_OTP_PKG.is_mfa_enabled now reads the company setting "twofa" (klb_setting_t
-- payload): 2FA is enforced at login when ANY company the user has [COLIBRI] on
-- requires it. The OTP challenge/verify flow was already wired in KLB_AUTH_PKG.
-- (No new objects; single package body.) Run as ktoure[brutus_prod] on DEV.
--------------------------------------------------------------------------------
set define off
set serveroutput on

prompt == OTP package (company-driven 2FA policy) ==
@@packages/KLB_OTP_PKG.pkb

prompt == Verify ==
select object_name, status from user_objects
 where object_name = 'KLB_OTP_PKG' and object_type = 'PACKAGE BODY';
