#pragma semicolon 1
#pragma newdecls required
#include <sourcemod>
#include <sdktools>

public Plugin myinfo = {
 name = "NiKo Local Headshot FX", author = "Local CSS adaptation",
 description = "Local BOT headshot audio confirmation and optional impact particles", version = "1.2"
};

ConVar gEnabled;
ConVar gAttackerAudio;
static const char gHeadshotSounds[][] = {
 "player/headshot1.wav", "player/headshot2.wav", "player/bhit_helmet-1.wav"
};
bool gSoundReady[sizeof(gHeadshotSounds)];
int gAttackerSounds;
int gLastAudioTick[MAXPLAYERS+1];
int gLastAudioAttacker[MAXPLAYERS+1];
int gLastAudioVictim[MAXPLAYERS+1];
int gParticle = -1;
int gDispatch = -1;
int gHits;
int gDemoRemaining;

public void OnPluginStart() {
 gEnabled = CreateConVar("sm_niko_headshot_fx", "1", "Enable local headshot-only blood FX", 0, true, 0.0, true, 1.0);
 gAttackerAudio = CreateConVar("sm_niko_headshot_audio", "1", "Confirm the human attacker's headshots against enemy bots", 0, true, 0.0, true, 1.0);
 HookEvent("player_hurt", OnHurt, EventHookMode_Post);
 HookEvent("player_death", OnDeath, EventHookMode_Post);
 RegConsoleCmd("sm_niko_fx_test", TestFX);
 RegConsoleCmd("sm_niko_fx_status", StatusFX);
 RegConsoleCmd("sm_niko_fx_demo", DemoFX);
 LogMessage("NiKo headshot plugin loaded; local LAN profile only.");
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
 for (int c = 1; c <= MaxClients; c++) gLastAudioVictim[c] = 0;
 for (int i = 0; i < sizeof(gHeadshotSounds); i++)
  gSoundReady[i] = PrecacheSound(gHeadshotSounds[i], true);
 gDemoRemaining = 0;
 LogMessage("Headshot particle registered: particle=%d dispatch=%d", gParticle, gDispatch);
}

bool LocalEnabled() {
 ConVar lan = FindConVar("sv_lan");
 return !IsDedicatedServer() && lan != null && lan.BoolValue && gEnabled.BoolValue;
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

bool PlayAttackerSound(int attacker, int victim, bool helmet) {
 if (IsDedicatedServer() || !gAttackerAudio.BoolValue || attacker <= 0 || victim <= 0
     || !IsClientInGame(attacker) || !IsClientInGame(victim)
     || IsFakeClient(attacker) || !IsFakeClient(victim)
     || GetClientTeam(attacker) < 2 || GetClientTeam(victim) < 2
     || GetClientTeam(attacker) == GetClientTeam(victim)) return false;
 int sound = helmet ? 2 : GetRandomInt(0, 1);
 if (!gSoundReady[sound]) return false;
 EmitSoundToClient(attacker, gHeadshotSounds[sound], attacker, SNDCHAN_AUTO, SNDLEVEL_NONE);
 gAttackerSounds++;
 return true;
}

public void OnDeath(Event event, const char[] name, bool dontBroadcast) {
 if (IsDedicatedServer() || !gAttackerAudio.BoolValue || !event.GetBool("headshot")) return;
 int attackerId = event.GetInt("attacker"), victimId = event.GetInt("userid");
 if (attackerId <= 0 || victimId <= 0 || attackerId == victimId) return;
 DataPack data = new DataPack();
 data.WriteCell(attackerId);
 data.WriteCell(victimId);
 data.WriteCell(GetGameTickCount());
 RequestFrame(DeathAudioFallback, data);
}

public void DeathAudioFallback(DataPack data) {
 data.Reset();
 int attackerId = data.ReadCell(), victimId = data.ReadCell(), deathTick = data.ReadCell();
 delete data;
 int victim = GetClientOfUserId(victimId);
 if (victim <= 0) return;
 // A normal lethal hit can emit hurt and death in either order in the same tick.
 if (gLastAudioVictim[victim] == victimId && gLastAudioAttacker[victim] == attackerId
     && gLastAudioTick[victim] == deathTick) return;
 PlayAttackerSound(GetClientOfUserId(attackerId), victim, false);
}

public void OnHurt(Event event, const char[] name, bool dontBroadcast) {
 if (IsDedicatedServer() || event.GetInt("hitgroup") != 1 || event.GetInt("dmg_health") <= 0) return;
 int victim = GetClientOfUserId(event.GetInt("userid"));
 int attacker = GetClientOfUserId(event.GetInt("attacker"));
 if (victim <= 0 || attacker <= 0 || victim == attacker || !IsClientInGame(victim) || !IsClientInGame(attacker)) return;
 char weapon[48]; event.GetString("weapon", weapon, sizeof(weapon));
 if (StrEqual(weapon,"knife") || StrEqual(weapon,"hegrenade")) return;
 if (PlayAttackerSound(attacker, victim, event.GetInt("dmg_armor") > 0)) {
  gLastAudioTick[victim] = GetGameTickCount();
  gLastAudioAttacker[victim] = event.GetInt("attacker");
  gLastAudioVictim[victim] = event.GetInt("userid");
 }
 if (!LocalEnabled()) return;
 float position[3], source[3], direction[3], angles[3];
 GetClientEyePosition(victim, position); GetClientEyePosition(attacker, source);
 MakeVectorFromPoints(source, position, direction); GetVectorAngles(direction, angles);
 SpawnFX(position, angles); gHits++;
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
 ReplyToCommand(client,"NiKo FX: enabled=%d particle=%d dispatch=%d head_hits=%d attacker_audio=%d sounds_sent=%d",LocalEnabled(),gParticle,gDispatch,gHits,gAttackerAudio.BoolValue,gAttackerSounds);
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
