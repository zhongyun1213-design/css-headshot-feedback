#pragma semicolon 1
#pragma newdecls required
#include <sourcemod>
#include <sdktools>

public Plugin myinfo = {
 name = "NiKo Local Headshot FX", author = "Local CSS adaptation",
 description = "CS2 attacker headshot samples and optional impact particles", version = "1.5"
};

ConVar gEnabled;
ConVar gAttackerAudio;
ConVar gAttackerVolume;
static const char gAttackerCues[][] = {
 "donk_cs2_hit/headshot_noarmor_01.wav", "donk_cs2_hit/headshot_noarmor_02.wav",
 "donk_cs2_hit/headshot_noarmor_03.wav", "donk_cs2_hit/headshot_noarmor_04.wav",
 "donk_cs2_hit/headshot_noarmor_05.wav", "donk_cs2_hit/headshot_armor_e1.wav",
 "donk_cs2_hit/headshot_armor_flesh.wav"
};
bool gSoundReady[sizeof(gAttackerCues)];
char gLastCue[24];
int gLastArmorTick[MAXPLAYERS+1];
int gLastArmorVictim[MAXPLAYERS+1];
int gAttackerSounds;
int gLastAudioTick[MAXPLAYERS+1];
int gLastAudioAttacker[MAXPLAYERS+1];
int gLastAudioVictim[MAXPLAYERS+1];
int gLastParticleTick[MAXPLAYERS+1];
int gLastParticleAttacker[MAXPLAYERS+1];
int gLastParticleVictim[MAXPLAYERS+1];
int gParticle = -1;
int gDispatch = -1;
int gHits;
int gDemoRemaining;

public void OnPluginStart() {
 gEnabled = CreateConVar("sm_niko_headshot_fx", "1", "Enable local headshot-only blood FX", 0, true, 0.0, true, 1.0);
 gAttackerAudio = CreateConVar("sm_niko_headshot_audio", "1", "Enable CS2 attacker feedback samples when installed", 0, true, 0.0, true, 1.0);
 gAttackerVolume = CreateConVar("sm_niko_headshot_volume", "1.0", "Scale the sample volumes from the CS2 attacker events", 0, true, 0.0, true, 1.0);
 HookEvent("player_hurt", OnHurt, EventHookMode_Post);
 HookEvent("player_death", OnDeath, EventHookMode_Post);
 RegConsoleCmd("sm_niko_fx_test", TestFX);
 RegConsoleCmd("sm_niko_fx_status", StatusFX);
 RegConsoleCmd("sm_niko_fx_demo", DemoFX);
 LogMessage("NiKo headshot feedback loaded for local listen servers.");
}

int RegisterName(const char[] tableName, const char[] value) {
 int table = FindStringTable(tableName);
 if (table == INVALID_STRING_TABLE) return -1;
 int index = FindStringIndex(table, value);
 if (index != INVALID_STRING_INDEX) return index;
 bool locked = LockStringTables(false);
 AddToStringTable(table, value);
 index = FindStringIndex(table, value);
 LockStringTables(locked);
 return index;
}

public void OnMapStart() {
 gParticle = RegisterName("ParticleEffectNames", "niko_csgo_headshot");
 gDispatch = RegisterName("EffectDispatch", "ParticleEffect");
 gHits = 0;
 gAttackerSounds = 0;
 gLastCue[0] = '\0';
 for (int c = 1; c <= MaxClients; c++) {
  gLastAudioVictim[c] = 0;
  gLastParticleVictim[c] = 0;
  gLastArmorVictim[c] = 0;
 }
 for (int i = 0; i < sizeof(gAttackerCues); i++) {
  char path[PLATFORM_MAX_PATH];
  Format(path, sizeof(path), "sound/%s", gAttackerCues[i]);
  gSoundReady[i] = FileExists(path, true) && PrecacheSound(gAttackerCues[i], true);
 }
 gDemoRemaining = 0;
 LogMessage("Headshot particle registered: particle=%d dispatch=%d", gParticle, gDispatch);
}

bool LocalEnabled() {
 return !IsDedicatedServer() && gEnabled.BoolValue;
}

void SpawnFX(const float position[3], const float angles[3]) {
 if (gParticle < 0 || gDispatch < 0) return;
 TE_Start("EffectDispatch");
 TE_WriteFloat("m_vOrigin[0]", position[0]);
 TE_WriteFloat("m_vOrigin[1]", position[1]);
 TE_WriteFloat("m_vOrigin[2]", position[2]);
 TE_WriteFloat("m_vStart[0]", position[0]);
 TE_WriteFloat("m_vStart[1]", position[1]);
 TE_WriteFloat("m_vStart[2]", position[2]);
 TE_WriteVector("m_vAngles", angles);
 TE_WriteNum("m_nHitBox", gParticle);
 TE_WriteNum("m_iEffectName", gDispatch);
 TE_WriteNum("m_fFlags", 0);
 TE_WriteNum("entindex", 0);
 TE_SendToAll();
}

bool PlayAttackerSound(int attacker, int victim, bool armored, bool lethal) {
 if (IsDedicatedServer() || !gAttackerAudio.BoolValue
     || gAttackerVolume.FloatValue <= 0.0 || attacker <= 0 || victim <= 0
     || !IsClientInGame(attacker) || !IsClientInGame(victim)
     || IsFakeClient(attacker) || !IsFakeClient(victim)
     || GetClientTeam(attacker) < 2 || GetClientTeam(victim) < 2
     || GetClientTeam(attacker) == GetClientTeam(victim)) return false;
 int sample = armored ? 5 : GetRandomInt(0, 4);
 if (!gSoundReady[sample] || (armored && lethal && !gSoundReady[6])) return false;
 float volume = lethal ? (armored ? 0.6 : 0.4) : 0.5;
 EmitSoundToClient(attacker, gAttackerCues[sample], attacker, SNDCHAN_AUTO,
                   SNDLEVEL_NONE, SND_NOFLAGS, volume * gAttackerVolume.FloatValue);
 if (armored && lethal)
  EmitSoundToClient(attacker, gAttackerCues[6], attacker, SNDCHAN_AUTO,
                    SNDLEVEL_NONE, SND_NOFLAGS, 0.3 * gAttackerVolume.FloatValue);
 Format(gLastCue, sizeof(gLastCue), "%s_%s", armored ? "helmet" : "bare", lethal ? "kill" : "hit");
 gAttackerSounds++;
 return true;
}

public void OnDeath(Event event, const char[] name, bool dontBroadcast) {
 if (IsDedicatedServer() || !event.GetBool("headshot")) return;
 int attackerId = event.GetInt("attacker"), victimId = event.GetInt("userid");
 if (attackerId <= 0 || victimId <= 0 || attackerId == victimId) return;
 int attacker = GetClientOfUserId(attackerId), victim = GetClientOfUserId(victimId);
 if (attacker <= 0 || victim <= 0 || !IsClientInGame(attacker) || !IsClientInGame(victim)) return;
 float position[3], angles[3];
 GetImpactPose(attacker, victim, position, angles);
 DataPack data = new DataPack();
 data.WriteCell(attackerId);
 data.WriteCell(victimId);
 data.WriteCell(GetGameTickCount());
 data.WriteCell(GetEntProp(victim, Prop_Send, "m_bHasHelmet") != 0);
 for (int i = 0; i < 3; i++) {
  data.WriteFloat(position[i]);
  data.WriteFloat(angles[i]);
 }
 RequestFrame(DeathFeedbackFallback, data);
}

public void DeathFeedbackFallback(DataPack data) {
 data.Reset();
 int attackerId = data.ReadCell(), victimId = data.ReadCell(), deathTick = data.ReadCell();
 bool armored = data.ReadCell() != 0;
 float position[3], angles[3];
 for (int i = 0; i < 3; i++) {
  position[i] = data.ReadFloat();
  angles[i] = data.ReadFloat();
 }
 delete data;
 int victim = GetClientOfUserId(victimId);
 int attacker = GetClientOfUserId(attackerId);
 if (victim <= 0 || attacker <= 0 || !IsClientInGame(victim) || !IsClientInGame(attacker)) return;
 armored = armored || (gLastArmorVictim[victim] == victimId && gLastArmorTick[victim] == deathTick);
 // A normal lethal hit can emit hurt and death in either order in the same tick.
 if (gLastAudioVictim[victim] != victimId || gLastAudioAttacker[victim] != attackerId
     || gLastAudioTick[victim] != deathTick) PlayAttackerSound(attacker, victim, armored, true);
 if (LocalEnabled() && (gLastParticleVictim[victim] != victimId
     || gLastParticleAttacker[victim] != attackerId || gLastParticleTick[victim] != deathTick)) {
  SpawnFX(position, angles);
  gHits++;
 }
}

void GetImpactPose(int attacker, int victim, float position[3], float angles[3]) {
 float source[3], direction[3];
 GetClientEyePosition(victim, position);
 GetClientEyePosition(attacker, source);
 MakeVectorFromPoints(source, position, direction);
 GetVectorAngles(direction, angles);
}

public void OnHurt(Event event, const char[] name, bool dontBroadcast) {
 if (IsDedicatedServer() || event.GetInt("hitgroup") != 1
     || (event.GetInt("dmg_health") <= 0 && event.GetInt("dmg_armor") <= 0)) return;
 int victim = GetClientOfUserId(event.GetInt("userid"));
 int attacker = GetClientOfUserId(event.GetInt("attacker"));
 if (victim <= 0 || attacker <= 0 || victim == attacker || !IsClientInGame(victim) || !IsClientInGame(attacker)) return;
 char weapon[48]; event.GetString("weapon", weapon, sizeof(weapon));
 if (StrEqual(weapon,"knife") || StrEqual(weapon,"hegrenade")) return;
 bool armored = event.GetInt("dmg_armor") > 0;
 if (armored) {
  gLastArmorVictim[victim] = event.GetInt("userid");
  gLastArmorTick[victim] = GetGameTickCount();
 }
 // Let the death event select the lethal mix, including the separate helmet layer.
 if (event.GetInt("health") > 0 && PlayAttackerSound(attacker, victim, armored, false)) {
  gLastAudioTick[victim] = GetGameTickCount();
  gLastAudioAttacker[victim] = event.GetInt("attacker");
  gLastAudioVictim[victim] = event.GetInt("userid");
 }
 if (!LocalEnabled()) return;
 float position[3], angles[3];
 GetImpactPose(attacker, victim, position, angles);
 SpawnFX(position, angles); gHits++;
 gLastParticleTick[victim] = GetGameTickCount();
 gLastParticleAttacker[victim] = event.GetInt("attacker");
 gLastParticleVictim[victim] = event.GetInt("userid");
 LogMessage("Headshot FX #%d: attacker=%d victim=%d", gHits, attacker, victim);
}

public Action TestFX(int client, int args) {
 if (client <= 0) {
  for (int i=1; i<=MaxClients; i++) if (IsClientInGame(i) && !IsFakeClient(i)) { client=i; break; }
 }
 if (client <= 0 || !LocalEnabled() || !IsClientInGame(client)) return Plugin_Handled;
 float position[3], angles[3], viewDirection[3];
 GetClientEyePosition(client, position); GetClientEyeAngles(client, angles);
 GetAngleVectors(angles, viewDirection, NULL_VECTOR, NULL_VECTOR);
 for (int i=0; i<3; i++) position[i] += viewDirection[i]*40.0;
 SpawnFX(position, angles);
 LogMessage("Manual headshot particle test dispatched.");
 return Plugin_Handled;
}

public Action StatusFX(int client, int args) {
 ReplyToCommand(client,"NiKo FX: enabled=%d particle=%d dispatch=%d head_hits=%d attacker_audio=%d sounds_sent=%d last_cue=%s",LocalEnabled(),gParticle,gDispatch,gHits,gAttackerAudio.BoolValue,gAttackerSounds,gLastCue);
 return Plugin_Handled;
}

public Action DemoFX(int client, int args) {
 if (client <= 0) {
  for (int i=1; i<=MaxClients; i++) if (IsClientInGame(i) && !IsFakeClient(i)) { client=i; break; }
 }
 if (client <= 0 || !LocalEnabled() || gDemoRemaining > 0) return Plugin_Handled;
 gDemoRemaining = args > 0 ? GetCmdArgInt(1) : 18;
 if (gDemoRemaining < 1) gDemoRemaining = 1;
 if (gDemoRemaining > 180) gDemoRemaining = 180;
 CreateTimer(0.35, DemoTick, GetClientUserId(client), TIMER_REPEAT | TIMER_FLAG_NO_MAPCHANGE);
 return Plugin_Handled;
}

public Action DemoTick(Handle timer, any userid) {
 int client = GetClientOfUserId(userid);
 if (client <= 0 || !IsClientInGame(client) || !LocalEnabled() || gDemoRemaining-- <= 0) {
  gDemoRemaining = 0;
  return Plugin_Stop;
 }
 TestFX(client, 0);
 return Plugin_Continue;
}
