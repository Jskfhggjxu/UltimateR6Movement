local __r6m_noop = function() end

local CONFIG = {
	DisableDefaultAnimate = true,
	HeadSizeFix           = true,
	NoCollisionLocal      = false,
	DeathScreen           = false,
	UseLocalAnimations    = true,
	AssetFolder           = "ToryAssets/UltimateR6Movement",
	AssetBaseURL          = "https://raw.githubusercontent.com/Jskfhggjxu/UltimateR6Movement/main/",
	Reanimate             = true,

	Verbose               = false,
}

local SOURCES = {
	[1] = [[

local CameraShaker = {}
CameraShaker.__index = CameraShaker

local profileBegin = debug.profilebegin
local profileEnd = debug.profileend
local profileTag = "CameraShakerUpdate"

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local RAD = math.rad
local v3Zero = V3()

local CameraShakeInstance = require(script.CameraShakeInstance)
local CameraShakeState = CameraShakeInstance.CameraShakeState

local defaultPosInfluence = V3(0.15, 0.15, 0.15)
local defaultRotInfluence = V3(1, 1, 1)

CameraShaker.CameraShakeInstance = CameraShakeInstance
CameraShaker.Presets = require(script.CameraShakePresets)

function CameraShaker.new(renderPriority, callback)

	assert(type(renderPriority) == "number", "RenderPriority must be a number (e.g.: Enum.RenderPriority.Camera.Value)")
	assert(type(callback) == "function", "Callback must be a function")

	local self = setmetatable({
		_running = false;
		_renderName = "CameraShaker";
		_renderPriority = renderPriority;
		_posAddShake = v3Zero;
		_rotAddShake = v3Zero;
		_camShakeInstances = {};
		_removeInstances = {};
		_callback = callback;
	}, CameraShaker)

	return self

end

function CameraShaker:Start()
	if (self._running) then return end
	self._running = true
	local callback = self._callback
	game:GetService("RunService"):BindToRenderStep(self._renderName, self._renderPriority, function(dt)
		profileBegin(profileTag)
		local cf = self:Update(dt)
		profileEnd()
		callback(cf)
	end)
end

function CameraShaker:Stop()
	if (not self._running) then return end
	game:GetService("RunService"):UnbindFromRenderStep(self._renderName)
	self._running = false
end

function CameraShaker:StopSustained(duration)
	for _,c in pairs(self._camShakeInstances) do
		if (c.fadeOutDuration == 0) then
			c:StartFadeOut(duration or c.fadeInDuration)
		end
	end
end

function CameraShaker:Update(dt)

	local posAddShake = v3Zero
	local rotAddShake = v3Zero

	local instances = self._camShakeInstances

	for i = 1,#instances do

		local c = instances[i]
		local state = c:GetState()

		if (state == CameraShakeState.Inactive and c.DeleteOnInactive) then
			self._removeInstances[#self._removeInstances + 1] = i
		elseif (state ~= CameraShakeState.Inactive) then
			local shake = c:UpdateShake(dt)
			posAddShake = posAddShake + (shake * c.PositionInfluence)
			rotAddShake = rotAddShake + (shake * c.RotationInfluence)
		end

	end

	for i = #self._removeInstances,1,-1 do
		local instIndex = self._removeInstances[i]
		table.remove(instances, instIndex)
		self._removeInstances[i] = nil
	end

	return CF(posAddShake) *
			ANG(0, RAD(rotAddShake.Y), 0) *
			ANG(RAD(rotAddShake.X), 0, RAD(rotAddShake.Z))

end

function CameraShaker:Shake(shakeInstance)
	assert(type(shakeInstance) == "table" and shakeInstance._camShakeInstance, "ShakeInstance must be of type CameraShakeInstance")
	self._camShakeInstances[#self._camShakeInstances + 1] = shakeInstance
	return shakeInstance
end

function CameraShaker:ShakeSustain(shakeInstance)
	assert(type(shakeInstance) == "table" and shakeInstance._camShakeInstance, "ShakeInstance must be of type CameraShakeInstance")
	self._camShakeInstances[#self._camShakeInstances + 1] = shakeInstance
	shakeInstance:StartFadeIn(shakeInstance.fadeInDuration)
	return shakeInstance
end

function CameraShaker:ShakeOnce(magnitude, roughness, fadeInTime, fadeOutTime, posInfluence, rotInfluence)
	local shakeInstance = CameraShakeInstance.new(magnitude, roughness, fadeInTime, fadeOutTime)
	shakeInstance.PositionInfluence = (typeof(posInfluence) == "Vector3" and posInfluence or defaultPosInfluence)
	shakeInstance.RotationInfluence = (typeof(rotInfluence) == "Vector3" and rotInfluence or defaultRotInfluence)
	self._camShakeInstances[#self._camShakeInstances + 1] = shakeInstance
	return shakeInstance
end

function CameraShaker:StartShake(magnitude, roughness, fadeInTime, posInfluence, rotInfluence)
	local shakeInstance = CameraShakeInstance.new(magnitude, roughness, fadeInTime)
	shakeInstance.PositionInfluence = (typeof(posInfluence) == "Vector3" and posInfluence or defaultPosInfluence)
	shakeInstance.RotationInfluence = (typeof(rotInfluence) == "Vector3" and rotInfluence or defaultRotInfluence)
	shakeInstance:StartFadeIn(fadeInTime)
	self._camShakeInstances[#self._camShakeInstances + 1] = shakeInstance
	return shakeInstance
end

return CameraShaker]],
	[2] = [[

local CameraShakeInstance = {}
CameraShakeInstance.__index = CameraShakeInstance

local V3 = Vector3.new
local NOISE = math.noise

CameraShakeInstance.CameraShakeState = {
	FadingIn = 0;
	FadingOut = 1;
	Sustained = 2;
	Inactive = 3;
}

function CameraShakeInstance.new(magnitude, roughness, fadeInTime, fadeOutTime)

	if (fadeInTime == nil) then fadeInTime = 0 end
	if (fadeOutTime == nil) then fadeOutTime = 0 end

	assert(type(magnitude) == "number", "Magnitude must be a number")
	assert(type(roughness) == "number", "Roughness must be a number")
	assert(type(fadeInTime) == "number", "FadeInTime must be a number")
	assert(type(fadeOutTime) == "number", "FadeOutTime must be a number")

	local self = setmetatable({
		Magnitude = magnitude;
		Roughness = roughness;
		PositionInfluence = V3();
		RotationInfluence = V3();
		DeleteOnInactive = true;
		roughMod = 1;
		magnMod = 1;
		fadeOutDuration = fadeOutTime;
		fadeInDuration = fadeInTime;
		sustain = (fadeInTime > 0);
		currentFadeTime = (fadeInTime > 0 and 0 or 1);
		tick = Random.new():NextNumber(-100, 100);
		_camShakeInstance = true;
	}, CameraShakeInstance)

	return self

end

function CameraShakeInstance:UpdateShake(dt)

	local _tick = self.tick
	local currentFadeTime = self.currentFadeTime

	local offset = V3(
		NOISE(_tick, 0) * 0.5,
		NOISE(0, _tick) * 0.5,
		NOISE(_tick, _tick) * 0.5
	)

	if (self.fadeInDuration > 0 and self.sustain) then
		if (currentFadeTime < 1) then
			currentFadeTime = currentFadeTime + (dt / self.fadeInDuration)
		elseif (self.fadeOutDuration > 0) then
			self.sustain = false
		end
	end

	if (not self.sustain) then
		currentFadeTime = currentFadeTime - (dt / self.fadeOutDuration)
	end

	if (self.sustain) then
		self.tick = _tick + (dt * self.Roughness * self.roughMod)
	else
		self.tick = _tick + (dt * self.Roughness * self.roughMod * currentFadeTime)
	end

	self.currentFadeTime = currentFadeTime

	return offset * self.Magnitude * self.magnMod * currentFadeTime

end

function CameraShakeInstance:StartFadeOut(fadeOutTime)
	if (fadeOutTime == 0) then
		self.currentFadeTime = 0
	end
	self.fadeOutDuration = fadeOutTime
	self.fadeInDuration = 0
	self.sustain = false
end

function CameraShakeInstance:StartFadeIn(fadeInTime)
	if (fadeInTime == 0) then
		self.currentFadeTime = 1
	end
	self.fadeInDuration = fadeInTime or self.fadeInDuration
	self.fadeOutDuration = 0
	self.sustain = true
end

function CameraShakeInstance:GetScaleRoughness()
	return self.roughMod
end

function CameraShakeInstance:SetScaleRoughness(v)
	self.roughMod = v
end

function CameraShakeInstance:GetScaleMagnitude()
	return self.magnMod
end

function CameraShakeInstance:SetScaleMagnitude(v)
	self.magnMod = v
end

function CameraShakeInstance:GetNormalizedFadeTime()
	return self.currentFadeTime
end

function CameraShakeInstance:IsShaking()
	return (self.currentFadeTime > 0 or self.sustain)
end

function CameraShakeInstance:IsFadingOut()
	return ((not self.sustain) and self.currentFadeTime > 0)
end

function CameraShakeInstance:IsFadingIn()
	return (self.currentFadeTime < 1 and self.sustain and self.fadeInDuration > 0)
end

function CameraShakeInstance:GetState()
	if (self:IsFadingIn()) then
		return CameraShakeInstance.CameraShakeState.FadingIn
	elseif (self:IsFadingOut()) then
		return CameraShakeInstance.CameraShakeState.FadingOut
	elseif (self:IsShaking()) then
		return CameraShakeInstance.CameraShakeState.Sustained
	else
		return CameraShakeInstance.CameraShakeState.Inactive
	end
end

return CameraShakeInstance]],
	[3] = [[

local CameraShakeInstance = require(script.Parent.CameraShakeInstance)

local CameraShakePresets = {

	Bump = function()
		local c = CameraShakeInstance.new(2.5, 4, 0.1, 0.75)
		c.PositionInfluence = Vector3.new(0.15, 0.15, 0.15)
		c.RotationInfluence = Vector3.new(1, 1, 1)
		return c
	end;

	Explosion = function()
		local c = CameraShakeInstance.new(2.5, 6, 0, 0.9)
		c.PositionInfluence = Vector3.new(0.25, 0.25, 0.25)
		c.RotationInfluence = Vector3.new(3.5, 1, 1)
		return c
	end;

	Dash = function()
		local c = CameraShakeInstance.new(2, 5, 0, 0.85)
		c.PositionInfluence = Vector3.new(0.15, 0.15, 0.15)
		c.RotationInfluence = Vector3.new(2, 1, 1)
		return c
	end;

	IceZ = function()
		local c = CameraShakeInstance.new(2.5, 6, 0, 0.9)
		c.PositionInfluence = Vector3.new(0.3, 0.3, 0.3)
		c.RotationInfluence = Vector3.new(3.5, 1, 1)
		return c
	end;

	LightningStrike = function()
		local c = CameraShakeInstance.new(2.5, 6, 0, 0.9)
		c.PositionInfluence = Vector3.new(0.25, 0.25, 0.25)
		c.RotationInfluence = Vector3.new(3.5, 1, 1)
		return c
	end;

	Hit = function()
		local c = CameraShakeInstance.new(1, 3, 0.1, 1)
		c.PositionInfluence = Vector3.new(0.1, 0.1, 0.1)
		c.RotationInfluence = Vector3.new(2, 1.05, 1.05)
		return c
	end;

	Twerk = function()
		local c = CameraShakeInstance.new(15, 20, 0.1, 10)
		c.PositionInfluence = Vector3.new(0.5, 0.5, 0.5)
		c.RotationInfluence = Vector3.new(4, 4, 4)
		return c
	end;

	Earthquake = function()
		local c = CameraShakeInstance.new(0.6, 3.5, 2, 10)
		c.PositionInfluence = Vector3.new(0.25, 0.25, 0.25)
		c.RotationInfluence = Vector3.new(1, 1, 4)
		return c
	end;

	BadTrip = function()
		local c = CameraShakeInstance.new(10, 0.15, 5, 10)
		c.PositionInfluence = Vector3.new(0, 0, 0.15)
		c.RotationInfluence = Vector3.new(2, 1, 4)
		return c
	end;

	HandheldCamera = function()
		local c = CameraShakeInstance.new(1, 0.25, 5, 10)
		c.PositionInfluence = Vector3.new(0, 0, 0)
		c.RotationInfluence = Vector3.new(1, 0.5, 0.5)
		return c
	end;

	Vibration = function()
		local c = CameraShakeInstance.new(0.4, 20, 2, 2)
		c.PositionInfluence = Vector3.new(0, 0.15, 0)
		c.RotationInfluence = Vector3.new(1.25, 0, 4)
		return c
	end;

	RoughDriving = function()
		local c = CameraShakeInstance.new(1, 2, 1, 1)
		c.PositionInfluence = Vector3.new(0, 0, 0)
		c.RotationInfluence = Vector3.new(1, 1, 1)
		return c
	end;

}

return setmetatable({}, {
	__index = function(t, i)
		local f = CameraShakePresets[i]
		if (type(f) == "function") then
			return f()
		end
		error("No preset found with index \"" .. i .. "\"")
	end;
})]],
	[4] = [[
local TS = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")

local cameraShaker = require(RS.CameraShaker)
local camera = workspace.CurrentCamera

local camShake = cameraShaker.new(Enum.RenderPriority.Camera.Value, function(shakeCFrame)
	camera.CFrame = camera.CFrame * shakeCFrame
end)

return function(Position, shakeStrength, maxMagnitude)
	local shakeMagnitude = (game.Players.LocalPlayer.Character.HumanoidRootPart.Position - Position).Magnitude
	if shakeMagnitude < maxMagnitude then
		camShake:Start()
		if shakeMagnitude >= 0 and shakeMagnitude < maxMagnitude/4 then
			camShake:ShakeOnce(shakeStrength/1.5, shakeStrength * 2, 0, 0.7)
		elseif shakeMagnitude > maxMagnitude/4 and shakeMagnitude < maxMagnitude/3 then
			camShake:ShakeOnce(shakeStrength/5, shakeStrength * 1.5, 0, 1)
		elseif shakeMagnitude > maxMagnitude/3 and shakeMagnitude < maxMagnitude/2 then
			camShake:ShakeOnce(shakeStrength/7.5, shakeStrength * 1, 0, 1.2)
		elseif shakeMagnitude > maxMagnitude/3.5 and shakeMagnitude < maxMagnitude then
			camShake:ShakeOnce(shakeStrength/10, shakeStrength * 0.5, 0, 1.5)
		end
	end
end
]],
	[5] = [[
export type SoundTable = {string}
export type SoundIds = {[string]: SoundTable}

local main = {}

local FootstepSetsFolder = script:WaitForChild("Footsteps")
local LandingSetsFolder = script:WaitForChild("Landing")
local JumpingSetsFolder = script:WaitForChild("Jumping")

local Sets = {}

main.MaterialMap = {
	[Enum.Material.Slate] = 		"Concrete",
	[Enum.Material.Concrete] = 		"Concrete",
	[Enum.Material.Brick] = 		"Concrete",
	[Enum.Material.Cobblestone] = 	"Concrete",
	[Enum.Material.Sandstone] =		"Concrete",
	[Enum.Material.Rock] = 			"Concrete",
	[Enum.Material.Basalt] = 		"Concrete",
	[Enum.Material.CrackedLava] = 	"Concrete",
	[Enum.Material.Asphalt] = 		"Concrete",
	[Enum.Material.Limestone] = 	"Concrete",
	[Enum.Material.Pavement] = 		"Concrete",

	[Enum.Material.Plastic] = 		"Tile",
	[Enum.Material.Marble] = 		"Tile",
	[Enum.Material.Neon] = 			"Tile",
	[Enum.Material.Granite] = 		"Tile",

	[Enum.Material.Wood] = 			"Wood",
	[Enum.Material.WoodPlanks] = 	"Wood",

	[Enum.Material.Water] = 		"Slosh",

	[Enum.Material.CorrodedMetal] = "Metal_Solid",
	[Enum.Material.DiamondPlate] = 	"Metal_Solid",
	[Enum.Material.Metal] = 		"Metal_Solid",

	[Enum.Material.Foil] = 			"Metal_Grate",

	[Enum.Material.Ground] = 		"Dirt",

	[Enum.Material.Grass] = 		"Grass",
	[Enum.Material.LeafyGrass] = 	"Grass",

	[Enum.Material.Fabric] = 		"Carpet",

	[Enum.Material.Pebble] = 		"Gravel",

	[Enum.Material.Snow] = 			"Snow",

	[Enum.Material.Sand] = 			"Sand",
	[Enum.Material.Salt] = 			"Sand",

	[Enum.Material.Ice] = 			"Glass",
	[Enum.Material.Glacier] = 		"Glass",
	[Enum.Material.Glass] = 		"Glass",

	[Enum.Material.SmoothPlastic] = "Rubber",
	[Enum.Material.ForceField] = 	"Rubber",

	[Enum.Material.Mud] = 			"Mud",
}

Sets[FootstepSetsFolder.Name] = {}
for _,v in pairs(FootstepSetsFolder:GetChildren()) do
	Sets[FootstepSetsFolder.Name][v.Name] = require(v)
end

Sets[LandingSetsFolder.Name] = {}
for _,v in pairs(LandingSetsFolder:GetChildren()) do
	Sets[LandingSetsFolder.Name][v.Name] = require(v)
end

Sets[JumpingSetsFolder.Name] = {}
for _,v in pairs(JumpingSetsFolder:GetChildren()) do
	Sets[JumpingSetsFolder.Name][v.Name] = require(v)
end

function main:CreateSoundGroup(parent:Instance?, name:string?, soundProperties:{string:any}?, isFolder:boolean?) : SoundGroup|Folder
	if not parent then __r6m_noop() end
	isFolder = isFolder or false
	soundProperties = soundProperties or {}
	parent = parent or workspace

	local SoundGroup = nil
	if not isFolder then
		SoundGroup = Instance.new("SoundGroup"); SoundGroup.Volume = 1; SoundGroup.Name = name or "Footsteps"
	else
		SoundGroup = Instance.new("Folder"); SoundGroup.Name = name or "Footsteps"
	end
	local index = 0
	for soundMaterial,soundList in pairs(main.SoundIds) do
		index = 0
		local sectionGroup = nil
		if not isFolder then
			sectionGroup = Instance.new("SoundGroup"); sectionGroup.Volume = 1; sectionGroup.Name = soundMaterial
		else
			sectionGroup = Instance.new("Folder"); sectionGroup.Name = soundMaterial
		end
		for _,soundId in pairs(soundList) do
			index += 1
			local soundEffect = Instance.new("Sound")
			soundEffect.Name = string.format("%s_%02i",soundMaterial:lower(),index)

			if not isFolder then
				soundEffect.SoundGroup = sectionGroup
			end
			for property,value in pairs(soundProperties) do
				soundEffect[property] = value
			end
			soundEffect.SoundId = soundId
			soundEffect.Parent = sectionGroup
		end
		sectionGroup.Parent = SoundGroup
	end

	SoundGroup.Parent = parent
	return SoundGroup
end

function main:GetTableFromMaterial(EnumItem : Enum.Material|string) : { [string]: {string}}
	if typeof(EnumItem) == "string" then
		EnumItem = Enum.Material[EnumItem]
	end
	return main.MaterialMap[EnumItem]
end

function main:GetRandomSound(SoundTable:{string}) : string
	return SoundTable[math.random(#SoundTable)]
end

function main:ConstructSound(Parent,ID,SoundGroup,Set)
	local Name = Parent.Name
	local sound = Instance.new("Sound")
	sound.SoundId = ID
	sound.Name = ID

	sound:SetAttribute("IsBass",Name == "Bass")
	sound:SetAttribute("DefaultVolume",Name == "Bass" and Set.DefaultBassVolume or Set.DefaultVolume)
	sound:SetAttribute("DefaultPitch", Set.DefaultPitch)
	sound:SetAttribute("DefaultRolloff", Set.DefaultRolloff)

	sound.Volume = sound:GetAttribute("DefaultVolume")
	sound.PlaybackSpeed = sound:GetAttribute("DefaultPitch")
	sound.RollOffMinDistance = sound:GetAttribute("DefaultRolloff")
	sound.RollOffMaxDistance = 250
	sound.RollOffMode = Enum.RollOffMode.InverseTapered

	sound.Parent = Parent
	if SoundGroup then
		sound.SoundGroup = SoundGroup
	elseif Parent:IsA("SoundGroup") then
		sound.SoundGroup = Parent
	end
	return sound
end

function main:GetCached(SoundGroup:SoundGroup, Type)
	local CachedSounds = {}

	do
		local function newdirectory(parent:Instance,name:string,instancetype:string)
			local directory = parent:FindFirstChild(name)
			if not directory then
				directory = Instance.new(instancetype or "Folder")
				if directory:IsA("SoundGroup") then
					directory.Volume = 1
				end
				directory.Name = name
				directory.Parent = parent
			end
			return directory
		end

		local function constructsound(id,name,set)
			if not SoundGroup:FindFirstChild(set) then
				newdirectory(SoundGroup,set)
			end

			local parent = newdirectory(SoundGroup[set],name,"SoundGroup")
			local sound = main:ConstructSound(parent,id, nil, Sets[Type][set])
			return sound
		end

		for setname,set in pairs(Sets[Type]) do
			CachedSounds[setname] = {}
			for Name, IDs in set.SoundIds do
				local result = {}
				for _, id in IDs do
					table.insert(result,constructsound(id,Name,setname))
				end
				CachedSounds[setname][Name] = result
			end
		end
	end

	return CachedSounds
end

return main]],
	[6] = [[
local Default = {
	DefaultBassVolume = 0.5,
	DefaultVolume = 0.5,

	DefaultPitch = 0.9,
	DefaultRolloff = 10,
}

Default.SoundIds = {
	["Bass"] = {
		"rbxassetid://9126748907",
		"rbxassetid://9126748813",
		"rbxassetid://9126748580",
		"rbxassetid://9126748691",
		"rbxassetid://9126748431",
		"rbxassetid://9126748324",
		"rbxassetid://9126748239",
		"rbxassetid://9126748185",
		"rbxassetid://9126748045",
		"rbxassetid://9126747958"
	},

	["Carpet"] = {
		"rbxassetid://9126748130",
		"rbxassetid://9126747861",
		"rbxassetid://9126747720",
		"rbxassetid://9126747529",
		"rbxassetid://9126747412",
		"rbxassetid://9126747283",
		"rbxassetid://9126746732",
		"rbxassetid://9126746837",
		"rbxassetid://9126747132",
		"rbxassetid://9126746984",
		"rbxassetid://9126746598",
		"rbxassetid://9126746481",
		"rbxassetid://9126746371",
		"rbxassetid://9126746291"
	},

	["Concrete"] = {
		"rbxassetid://9126746167",
		"rbxassetid://9126746098",
		"rbxassetid://9126745995",
		"rbxassetid://9126745877",
		"rbxassetid://9126745774",
		"rbxassetid://9126745574",
		"rbxassetid://9126745336",
		"rbxassetid://9126745241",
		"rbxassetid://9126745445",
		"rbxassetid://9126745052",
		"rbxassetid://9126745141",
		"rbxassetid://9126745676",
		"rbxassetid://9126744969",
		"rbxassetid://9126744894",
		"rbxassetid://9126744639",
		"rbxassetid://9126744789",
		"rbxassetid://9126744481"
	},

	["Dirt"] = {
		"rbxassetid://9126744390",
		"rbxassetid://9126744718",
		"rbxassetid://9126744263",
		"rbxassetid://9126744157",
		"rbxassetid://9126744066",
		"rbxassetid://9126744009",
		"rbxassetid://9126743796",
		"rbxassetid://9126743938",
		"rbxassetid://9126743711",
		"rbxassetid://9126743879",
		"rbxassetid://9126743613",
		"rbxassetid://9126743481",
		"rbxassetid://9126743338",
		"rbxassetid://9126743086"
	},

	["Glass"] = {
		"rbxassetid://9126742971",
		"rbxassetid://9126742461",
		"rbxassetid://9126742875",
		"rbxassetid://9126742786",
		"rbxassetid://9126743193",
		"rbxassetid://9126742680",
		"rbxassetid://9126742582",
		"rbxassetid://9126742510"
	},

	["Grass"] = {
		"rbxassetid://9126742396",
		"rbxassetid://9126741427",
		"rbxassetid://9126742333",
		"rbxassetid://9126742215",
		"rbxassetid://9126742271",
		"rbxassetid://9126742031",
		"rbxassetid://9126741934",
		"rbxassetid://9126742105",
		"rbxassetid://9126741826",
		"rbxassetid://9126741594",
		"rbxassetid://9126741512",
		"rbxassetid://9126741741",
		"rbxassetid://9126741674"
	},

	["Gravel"] = {
		"rbxassetid://9126741273",
		"rbxassetid://9126740393",
		"rbxassetid://9126741200",
		"rbxassetid://9126741051",
		"rbxassetid://9126741128",
		"rbxassetid://9126740951",
		"rbxassetid://9126740802",
		"rbxassetid://9126740724",
		"rbxassetid://9126740524",
		"rbxassetid://9126740623"
	},

	["Ladder"] = {
		"rbxassetid://9126740217",
		"rbxassetid://9126739039",
		"rbxassetid://9126740133",
		"rbxassetid://9126739947",
		"rbxassetid://9126740044",
		"rbxassetid://9126740305",
		"rbxassetid://9126739834",
		"rbxassetid://9126739622",
		"rbxassetid://9126739505",
		"rbxassetid://9126739406",
		"rbxassetid://9126739332",
		"rbxassetid://9126739229"
	},

	["Metal_Auto"] = {
		"rbxassetid://9126739090",
		"rbxassetid://9126738967",
		"rbxassetid://9126738896",
		"rbxassetid://9126738732",
		"rbxassetid://9126738543",
		"rbxassetid://9126738634"
	},

	["Metal_Chainlink"] = {
		"rbxassetid://9126738423",
		"rbxassetid://9126737791",
		"rbxassetid://9126738338",
		"rbxassetid://9126738197",
		"rbxassetid://9126738113",
		"rbxassetid://9126738032",
		"rbxassetid://9126737943",
		"rbxassetid://9126737853"
	},

	["Metal_Grate"] = {
		"rbxassetid://9126737728",
		"rbxassetid://9126736554",
		"rbxassetid://9126737597",
		"rbxassetid://9126737668",
		"rbxassetid://9126737506",
		"rbxassetid://9126737412",
		"rbxassetid://9126737315",
		"rbxassetid://9126737212",
		"rbxassetid://9126736947",
		"rbxassetid://9126737081",
		"rbxassetid://9126736863",
		"rbxassetid://9126736806",
		"rbxassetid://9126736642",
		"rbxassetid://9126736721"
	},

	["Metal_Solid"] = {
		"rbxassetid://9126736470",
		"rbxassetid://9126734921",
		"rbxassetid://9126736274",
		"rbxassetid://9126736354",
		"rbxassetid://9126736186",
		"rbxassetid://9126736049",
		"rbxassetid://9126735913",
		"rbxassetid://9126735734",
		"rbxassetid://9126735546",
		"rbxassetid://9126735474",
		"rbxassetid://9126735265",
		"rbxassetid://9126735374",
		"rbxassetid://9126735161",
		"rbxassetid://9126735028",
		"rbxassetid://9126735089",
		"rbxassetid://9126734972"
	},

	["Mud"] = {
		"rbxassetid://9126734842",
		"rbxassetid://9126734314",
		"rbxassetid://9126734778",
		"rbxassetid://9126734710",
		"rbxassetid://9126734613",
		"rbxassetid://9126734499",
		"rbxassetid://9126734365",
		"rbxassetid://9126734432",
		"rbxassetid://9126734244"
	},

	["Rubber"] = {
		"rbxassetid://9126734172",
		"rbxassetid://9126733896",
		"rbxassetid://9126734560",
		"rbxassetid://9126734010",
		"rbxassetid://9126733324",
		"rbxassetid://9126733766",
		"rbxassetid://9126733614",
		"rbxassetid://9126733493"
	},

	["Sand"] = {
		"rbxassetid://9126733118",
		"rbxassetid://9126733408",
		"rbxassetid://9126733225",
		"rbxassetid://9126732675",
		"rbxassetid://9126732571",
		"rbxassetid://9126732962",
		"rbxassetid://9126732962",
		"rbxassetid://9126732457",
		"rbxassetid://9126732862",
		"rbxassetid://9126732776",
		"rbxassetid://9126732334",
		"rbxassetid://9126732253"
	},

	["Slosh"] = {
		"rbxassetid://100559265363941",
		"rbxassetid://93891894311654",
		"rbxassetid://95248386561810",
		"rbxassetid://76294475620716",
	},

	["Snow"] = {
		"rbxassetid://9126732128",
		"rbxassetid://9126731099",
		"rbxassetid://9126732016",
		"rbxassetid://9126731951",
		"rbxassetid://9126731877",
		"rbxassetid://9126731632",
		"rbxassetid://9126731493",
		"rbxassetid://9126731343",
		"rbxassetid://9126731790",
		"rbxassetid://9126731243",
		"rbxassetid://9126731169",
		"rbxassetid://9126730861"
	},

	["Tile"] = {
		"rbxassetid://9126730713",
		"rbxassetid://9126730782",
		"rbxassetid://9126731037",
		"rbxassetid://9126730980",
		"rbxassetid://9126730651",
		"rbxassetid://9126730563",
		"rbxassetid://9126730279",
		"rbxassetid://9126730403",
		"rbxassetid://9126730056",
		"rbxassetid://9126730172",
		"rbxassetid://9126729836",
		"rbxassetid://9126730472",
		"rbxassetid://9126729938",
		"rbxassetid://9126729706"
	},

	["Wood"] = {
		"rbxassetid://9126931624",
		"rbxassetid://9126931515",
		"rbxassetid://9126931417",
		"rbxassetid://9126931322",
		"rbxassetid://9126931699",
		"rbxassetid://9126931235",
		"rbxassetid://9126931169",
		"rbxassetid://9126931026",
		"rbxassetid://9126930953",
		"rbxassetid://9126930885",
		"rbxassetid://9126930789",
		"rbxassetid://9126930647",
		"rbxassetid://9126930516",
		"rbxassetid://9126930598",
		"rbxassetid://9126930718"
	}
}

return Default]],
	[7] = [[
local Fart = {
	DefaultBassVolume = 1,
	DefaultVolume = 0.2,

	DefaultPitch = 0.9,
	DefaultRolloff = 3,
}

Fart.SoundIds = {
	["Bass"] = {
		"rbxassetid://9126748907",
		"rbxassetid://9126748813",
		"rbxassetid://9126748580",
		"rbxassetid://9126748691",
		"rbxassetid://9126748431",
		"rbxassetid://9126748324",
		"rbxassetid://9126748239",
		"rbxassetid://9126748185",
		"rbxassetid://9126748045",
		"rbxassetid://9126747958"
	},

	["Carpet"] = {
		"rbxassetid://8551016315",
	},

	["Concrete"] = {
		"rbxassetid://8551016315",
	},

	["Dirt"] = {
		"rbxassetid://8551016315",
	},

	["Glass"] = {
		"rbxassetid://8551016315",
	},

	["Grass"] = {
		"rbxassetid://8551016315",
	},

	["Gravel"] = {
		"rbxassetid://8551016315",
	},

	["Ladder"] = {
		"rbxassetid://8551016315",
	},

	["Metal_Auto"] = {
		"rbxassetid://8551016315",
	},

	["Metal_Chainlink"] = {
		"rbxassetid://8551016315",
	},

	["Metal_Grate"] = {
		"rbxassetid://8551016315",
	},

	["Metal_Solid"] = {
		"rbxassetid://8551016315",
	},

	["Mud"] = {
		"rbxassetid://8551016315",
	},

	["Rubber"] = {
		"rbxassetid://8551016315",
	},

	["Sand"] = {
		"rbxassetid://8551016315",
	},

	["Slosh"] = {
		"rbxassetid://8551016315",
	},

	["Snow"] = {
		"rbxassetid://8551016315",
	},

	["Tile"] = {
		"rbxassetid://8551016315",
	},

	["Wood"] = {
		"rbxassetid://8551016315",
	}
}

return Fart]],
	[8] = [[
local Default = {
	DefaultBassVolume = 1,
	DefaultVolume = 4,

	DefaultPitch = 0.9,
	DefaultRolloff = 15,
}

Default.SoundIds = {
	["Bass"] = {
		"rbxassetid://9126748907",
		"rbxassetid://9126748813",
		"rbxassetid://9126748580",
		"rbxassetid://9126748691",
		"rbxassetid://9126748431",
		"rbxassetid://9126748324",
		"rbxassetid://9126748239",
		"rbxassetid://9126748185",
		"rbxassetid://9126748045",
		"rbxassetid://9126747958"
	},

	["Carpet"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Concrete"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Dirt"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Glass"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Grass"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Gravel"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Ladder"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Metal_Auto"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Metal_Chainlink"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Metal_Grate"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Metal_Solid"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Mud"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Rubber"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Sand"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Slosh"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Snow"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Tile"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	},

	["Wood"] = {
		"rbxassetid://109353553631662",
		"rbxassetid://129018550886739",
		"rbxassetid://130534131095313",
	}
}

return Default]],
	[9] = [[
local Default = {
	DefaultBassVolume = 0.7,
	DefaultVolume = 0.7,

	DefaultPitch = .85,
	DefaultRolloff = 12,
}

Default.SoundIds = {
	["Bass"] = {
		"rbxassetid://9126748907",
		"rbxassetid://9126748813",
		"rbxassetid://9126748580",
		"rbxassetid://9126748691",
		"rbxassetid://9126748431",
		"rbxassetid://9126748324",
		"rbxassetid://9126748239",
		"rbxassetid://9126748185",
		"rbxassetid://9126748045",
		"rbxassetid://9126747958"
	},

	["Carpet"] = {
		"rbxassetid://6769749877",
		"rbxassetid://6769749980",
		"rbxassetid://6769749902",
	},

	["Concrete"] = {
		"rbxassetid://6769749948",
		"rbxassetid://6769750071",
		"rbxassetid://6769750030",
	},

	["Dirt"] = {
		"rbxassetid://6769749836",
		"rbxassetid://6769749795",
		"rbxassetid://6769749746",
	},

	["Glass"] = {
		"rbxassetid://9126742971",
		"rbxassetid://9126742461",
		"rbxassetid://9126742875",
		"rbxassetid://9126742786",
		"rbxassetid://9126743193",
		"rbxassetid://9126742680",
		"rbxassetid://9126742582",
		"rbxassetid://9126742510"
	},

	["Grass"] = {
		"rbxassetid://6769749877",
		"rbxassetid://6769749980",
		"rbxassetid://6769749902",
	},

	["Gravel"] = {
		"rbxassetid://6769749836",
		"rbxassetid://6769749795",
		"rbxassetid://6769749746",
	},

	["Metal_Auto"] = {
		"rbxassetid://9126739090",
		"rbxassetid://9126738967",
		"rbxassetid://9126738896",
		"rbxassetid://9126738732",
		"rbxassetid://9126738543",
		"rbxassetid://9126738634"
	},

	["Metal_Chainlink"] = {
		"rbxassetid://9126738423",
		"rbxassetid://9126737791",
		"rbxassetid://9126738338",
		"rbxassetid://9126738197",
		"rbxassetid://9126738113",
		"rbxassetid://9126738032",
		"rbxassetid://9126737943",
		"rbxassetid://9126737853"
	},

	["Metal_Grate"] = {
		"rbxassetid://9126737728",
		"rbxassetid://9126736554",
		"rbxassetid://9126737597",
		"rbxassetid://9126737668",
		"rbxassetid://9126737506",
		"rbxassetid://9126737412",
		"rbxassetid://9126737315",
		"rbxassetid://9126737212",
		"rbxassetid://9126736947",
		"rbxassetid://9126737081",
		"rbxassetid://9126736863",
		"rbxassetid://9126736806",
		"rbxassetid://9126736642",
		"rbxassetid://9126736721"
	},

	["Metal_Solid"] = {
		"rbxassetid://6769749711",
		"rbxassetid://6769749680",
		"rbxassetid://6769749620",
	},

	["Mud"] = {
		"rbxassetid://9126734842",
		"rbxassetid://9126734314",
		"rbxassetid://9126734778",
		"rbxassetid://9126734710",
		"rbxassetid://9126734613",
		"rbxassetid://9126734499",
		"rbxassetid://9126734365",
		"rbxassetid://9126734432",
		"rbxassetid://9126734244"
	},

	["Rubber"] = {
		"rbxassetid://6769749948",
		"rbxassetid://6769750071",
		"rbxassetid://6769750030",
	},

	["Sand"] = {
		"rbxassetid://6769749877",
		"rbxassetid://6769749980",
		"rbxassetid://6769749902",
	},

	["Slosh"] = {
		"rbxassetid://100559265363941",
		"rbxassetid://93891894311654",
		"rbxassetid://95248386561810",
		"rbxassetid://76294475620716",
	},

	["Snow"] = {
		"rbxassetid://6769749877",
		"rbxassetid://6769749980",
		"rbxassetid://6769749902",
	},

	["Tile"] = {
		"rbxassetid://6769749948",
		"rbxassetid://6769750071",
		"rbxassetid://6769750030",
	},

	["Wood"] = {
		"rbxassetid://6769749435",
		"rbxassetid://6769749386",
		"rbxassetid://6769749313",
	}
}

return Default]],
	[10] = [[
local Fart = {
	DefaultBassVolume = .5,
	DefaultVolume = 2,

	DefaultPitch = 0.9,
	DefaultRolloff = 3,
}

Fart.SoundIds = {
	["Bass"] = {
		"rbxassetid://9126748907",
		"rbxassetid://9126748813",
		"rbxassetid://9126748580",
		"rbxassetid://9126748691",
		"rbxassetid://9126748431",
		"rbxassetid://9126748324",
		"rbxassetid://9126748239",
		"rbxassetid://9126748185",
		"rbxassetid://9126748045",
		"rbxassetid://9126747958"
	},

	["Carpet"] = {
		"rbxassetid://8152780685",
	},

	["Concrete"] = {
		"rbxassetid://8152780685",
	},

	["Dirt"] = {
		"rbxassetid://8152780685",
	},

	["Glass"] = {
		"rbxassetid://8152780685",
	},

	["Grass"] = {
		"rbxassetid://8152780685",
	},

	["Gravel"] = {
		"rbxassetid://8152780685",
	},

	["Ladder"] = {
		"rbxassetid://8152780685",
	},

	["Metal_Auto"] = {
		"rbxassetid://8152780685",
	},

	["Metal_Chainlink"] = {
		"rbxassetid://8152780685",
	},

	["Metal_Grate"] = {
		"rbxassetid://8152780685",
	},

	["Metal_Solid"] = {
		"rbxassetid://8152780685",
	},

	["Mud"] = {
		"rbxassetid://8152780685",
	},

	["Rubber"] = {
		"rbxassetid://8152780685",
	},

	["Sand"] = {
		"rbxassetid://8152780685",
	},

	["Slosh"] = {
		"rbxassetid://8152780685",
	},

	["Snow"] = {
		"rbxassetid://8152780685",
	},

	["Tile"] = {
		"rbxassetid://8152780685",
	},

	["Wood"] = {
		"rbxassetid://8152780685",
	}
}

return Fart]],
	[11] = [[
local Default = {
	DefaultBassVolume = 0.7,
	DefaultVolume = 0.7,

	DefaultPitch = .85,
	DefaultRolloff = 35,
}

Default.SoundIds = {
	["Bass"] = {
		"rbxassetid://9126748907",
		"rbxassetid://9126748813",
		"rbxassetid://9126748580",
		"rbxassetid://9126748691",
		"rbxassetid://9126748431",
		"rbxassetid://9126748324",
		"rbxassetid://9126748239",
		"rbxassetid://9126748185",
		"rbxassetid://9126748045",
		"rbxassetid://9126747958"
	},

	["Carpet"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Concrete"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Dirt"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Glass"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Grass"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Gravel"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Metal_Auto"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Metal_Chainlink"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Metal_Grate"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Metal_Solid"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Mud"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Rubber"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Sand"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Slosh"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Snow"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Tile"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	},

	["Wood"] = {
		"rbxassetid://117185816509314",
		"rbxassetid://94326126511116",
		"rbxassetid://117454231326703",
	}
}

return Default]],
	[12] = [[
local Default = {
	DefaultBassVolume = 0.2,
	DefaultVolume = 0.5,

	DefaultPitch = 1,
	DefaultRolloff = 40,
}

Default.SoundIds = {
	["Bass"] = {
		"rbxassetid://9126748907",
		"rbxassetid://9126748813",
		"rbxassetid://9126748580",
		"rbxassetid://9126748691",
		"rbxassetid://9126748431",
		"rbxassetid://9126748324",
		"rbxassetid://9126748239",
		"rbxassetid://9126748185",
		"rbxassetid://9126748045",
		"rbxassetid://9126747958"
	},

	["Carpet"] = {
		"rbxassetid://6769749877",
		"rbxassetid://6769749980",
		"rbxassetid://6769749902",
	},

	["Concrete"] = {
		"rbxassetid://6769750660",
		"rbxassetid://6769750622",
		"rbxassetid://6769750580",
	},

	["Dirt"] = {
		"rbxassetid://6769742692",
		"rbxassetid://6769750425",
		"rbxassetid://6769742647",
	},

	["Glass"] = {
		"rbxassetid://9126742971",
		"rbxassetid://9126742461",
		"rbxassetid://9126742875",
		"rbxassetid://9126742786",
		"rbxassetid://9126743193",
		"rbxassetid://9126742680",
		"rbxassetid://9126742582",
		"rbxassetid://9126742510"
	},

	["Grass"] = {
		"rbxassetid://6769750505",
		"rbxassetid://6769750546",
		"rbxassetid://6769750467",
	},

	["Gravel"] = {
		"rbxassetid://6769750236",
		"rbxassetid://6769750425",
		"rbxassetid://6769750272",
	},

	["Metal_Auto"] = {
		"rbxassetid://9126739090",
		"rbxassetid://9126738967",
		"rbxassetid://9126738896",
		"rbxassetid://9126738732",
		"rbxassetid://9126738543",
		"rbxassetid://9126738634"
	},

	["Metal_Chainlink"] = {
		"rbxassetid://6769750335",
		"rbxassetid://6769750379",
		"rbxassetid://6769750305",
	},

	["Metal_Grate"] = {
		"rbxassetid://6769750335",
		"rbxassetid://6769750379",
		"rbxassetid://6769750305",
	},

	["Metal_Solid"] = {
		"rbxassetid://6769750335",
		"rbxassetid://6769750379",
		"rbxassetid://6769750305",
	},

	["Mud"] = {
		"rbxassetid://9126734842",
		"rbxassetid://9126734314",
		"rbxassetid://9126734778",
		"rbxassetid://9126734710",
		"rbxassetid://9126734613",
		"rbxassetid://9126734499",
		"rbxassetid://9126734365",
		"rbxassetid://9126734432",
		"rbxassetid://9126734244"
	},

	["Rubber"] = {
		"rbxassetid://6769750660",
		"rbxassetid://6769750622",
		"rbxassetid://6769750580",
	},

	["Sand"] = {
		"rbxassetid://6769750505",
		"rbxassetid://6769750546",
		"rbxassetid://6769750467",
	},

	["Slosh"] = {
		"rbxassetid://100559265363941",
		"rbxassetid://93891894311654",
		"rbxassetid://95248386561810",
		"rbxassetid://76294475620716",
	},

	["Snow"] = {
		"rbxassetid://6769749877",
		"rbxassetid://6769749980",
		"rbxassetid://6769749902",
	},

	["Tile"] = {
		"rbxassetid://6769750660",
		"rbxassetid://6769750622",
		"rbxassetid://6769750580",
	},

	["Wood"] = {
		"rbxassetid://6769750196",
		"rbxassetid://6769750157",
		"rbxassetid://6769750118",
	}
}

return Default]],
	[13] = [[
local Fart = {
	DefaultBassVolume = .2,
	DefaultVolume = .2,

	DefaultPitch = 2,
	DefaultRolloff = 3,
}

Fart.SoundIds = {
	["Bass"] = {
		"rbxassetid://9126748907",
		"rbxassetid://9126748813",
		"rbxassetid://9126748580",
		"rbxassetid://9126748691",
		"rbxassetid://9126748431",
		"rbxassetid://9126748324",
		"rbxassetid://9126748239",
		"rbxassetid://9126748185",
		"rbxassetid://9126748045",
		"rbxassetid://9126747958"
	},

	["Carpet"] = {
		"rbxassetid://8152780685",
	},

	["Concrete"] = {
		"rbxassetid://8152780685",
	},

	["Dirt"] = {
		"rbxassetid://8152780685",
	},

	["Glass"] = {
		"rbxassetid://8152780685",
	},

	["Grass"] = {
		"rbxassetid://8152780685",
	},

	["Gravel"] = {
		"rbxassetid://8152780685",
	},

	["Ladder"] = {
		"rbxassetid://8152780685",
	},

	["Metal_Auto"] = {
		"rbxassetid://8152780685",
	},

	["Metal_Chainlink"] = {
		"rbxassetid://8152780685",
	},

	["Metal_Grate"] = {
		"rbxassetid://8152780685",
	},

	["Metal_Solid"] = {
		"rbxassetid://8152780685",
	},

	["Mud"] = {
		"rbxassetid://8152780685",
	},

	["Rubber"] = {
		"rbxassetid://8152780685",
	},

	["Sand"] = {
		"rbxassetid://8152780685",
	},

	["Slosh"] = {
		"rbxassetid://8152780685",
	},

	["Snow"] = {
		"rbxassetid://8152780685",
	},

	["Tile"] = {
		"rbxassetid://8152780685",
	},

	["Wood"] = {
		"rbxassetid://8152780685",
	}
}

return Fart]],
	[14] = [[
local Default = {
	DefaultBassVolume = 0.2,
	DefaultVolume = 0.5,

	DefaultPitch = 1,
	DefaultRolloff = 50,
}

Default.SoundIds = {
	["Bass"] = {
		"rbxassetid://9126748907",
		"rbxassetid://9126748813",
		"rbxassetid://9126748580",
		"rbxassetid://9126748691",
		"rbxassetid://9126748431",
		"rbxassetid://9126748324",
		"rbxassetid://9126748239",
		"rbxassetid://9126748185",
		"rbxassetid://9126748045",
		"rbxassetid://9126747958"
	},

	["Carpet"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Concrete"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Dirt"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Glass"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Grass"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Gravel"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Metal_Auto"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Metal_Chainlink"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Metal_Grate"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Metal_Solid"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Mud"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Rubber"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Sand"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Slosh"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Snow"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Tile"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	},

	["Wood"] = {
		"rbxassetid://106116361617365",
		"rbxassetid://71482608669492",
		"rbxassetid://80026580557237",
	}
}

return Default]],
	[15] = [[

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local existing = playerGui:FindFirstChild("PixelHealthGui")
if existing then
	existing:Destroy()
end

local SEGMENT_COUNT = 10
local BAR_WIDTH = 220
local BAR_HEIGHT = 28
local SEGMENT_GAP = 3

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "PixelHealthGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

local basePosition = UDim2.new(0, 170, 1, -55)

local container = Instance.new("Frame")
container.Name = "HealthContainer"
container.Size = UDim2.new(0, 40 + BAR_WIDTH + 70, 0, BAR_HEIGHT + 10)
container.Position = basePosition
container.AnchorPoint = Vector2.new(0.5, 0.5)
container.BackgroundTransparency = 1
container.Parent = screenGui

local SHADOW_OFFSET = 4

local barShadow = Instance.new("Frame")
barShadow.Name = "BarShadow"
barShadow.Size = UDim2.new(0, BAR_WIDTH, 0, BAR_HEIGHT)
barShadow.Position = UDim2.new(0, 40 + SHADOW_OFFSET, 0.5, SHADOW_OFFSET)
barShadow.AnchorPoint = Vector2.new(0, 0.5)
barShadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
barShadow.BackgroundTransparency = 0.55
barShadow.BorderSizePixel = 0
barShadow.ZIndex = 1
barShadow.Parent = container

local barShadowCorner = Instance.new("UICorner")
barShadowCorner.CornerRadius = UDim.new(0, 3)
barShadowCorner.Parent = barShadow

local heartMatrix = {
	{0,1,1,0,0,1,1,0},
	{1,1,1,1,1,1,1,1},
	{1,1,1,1,1,1,1,1},
	{1,1,1,1,1,1,1,1},
	{0,1,1,1,1,1,1,0},
	{0,0,1,1,1,1,0,0},
	{0,0,0,1,1,0,0,0},
}

local pixelSize = 4

local heartShadowHolder = Instance.new("Frame")
heartShadowHolder.Name = "HeartShadow"
heartShadowHolder.Size = UDim2.new(0, 32, 0, 28)
heartShadowHolder.Position = UDim2.new(0, SHADOW_OFFSET, 0.5, SHADOW_OFFSET)
heartShadowHolder.AnchorPoint = Vector2.new(0, 0.5)
heartShadowHolder.BackgroundTransparency = 1
heartShadowHolder.ZIndex = 1
heartShadowHolder.Parent = container

for row = 1, #heartMatrix do
	for col = 1, #heartMatrix[row] do
		if heartMatrix[row][col] == 1 then
			local px = Instance.new("Frame")
			px.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			px.BackgroundTransparency = 0.55
			px.BorderSizePixel = 0
			px.ZIndex = 1
			px.Size = UDim2.new(0, pixelSize, 0, pixelSize)
			px.Position = UDim2.new(0, (col-1) * pixelSize, 0, (row-1) * pixelSize)
			px.Parent = heartShadowHolder
		end
	end
end

local heartHolder = Instance.new("Frame")
heartHolder.Name = "Heart"
heartHolder.Size = UDim2.new(0, 32, 0, 28)
heartHolder.Position = UDim2.new(0, 0, 0.5, 0)
heartHolder.AnchorPoint = Vector2.new(0, 0.5)
heartHolder.BackgroundTransparency = 1
heartHolder.ZIndex = 3
heartHolder.Parent = container

local heartCells = {}
for row = 1, #heartMatrix do
	for col = 1, #heartMatrix[row] do
		if heartMatrix[row][col] == 1 then
			local px = Instance.new("Frame")
			px.BackgroundColor3 = Color3.fromRGB(230, 40, 40)
			px.BorderSizePixel = 0
			px.ZIndex = 3
			px.Size = UDim2.new(0, pixelSize, 0, pixelSize)
			px.Position = UDim2.new(0, (col-1) * pixelSize, 0, (row-1) * pixelSize)
			px.Parent = heartHolder
			table.insert(heartCells, px)
		end
	end
end

local barOuter = Instance.new("Frame")
barOuter.Name = "BarOuter"
barOuter.Size = UDim2.new(0, BAR_WIDTH, 0, BAR_HEIGHT)
barOuter.Position = UDim2.new(0, 40, 0.5, 0)
barOuter.AnchorPoint = Vector2.new(0, 0.5)
barOuter.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
barOuter.BackgroundTransparency = 0
barOuter.BorderSizePixel = 0
barOuter.ZIndex = 2
barOuter.Parent = container

local barStroke = Instance.new("UIStroke")
barStroke.Name = "BarStroke"
barStroke.Color = Color3.fromRGB(255, 255, 255)
barStroke.Thickness = 2
barStroke.Parent = barOuter

local segLayout = Instance.new("UIListLayout")
segLayout.FillDirection = Enum.FillDirection.Horizontal
segLayout.Padding = UDim.new(0, SEGMENT_GAP)
segLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
segLayout.VerticalAlignment = Enum.VerticalAlignment.Center
segLayout.SortOrder = Enum.SortOrder.LayoutOrder
segLayout.Parent = barOuter

local segPadding = Instance.new("UIPadding")
segPadding.PaddingLeft = UDim.new(0, 4)
segPadding.PaddingRight = UDim.new(0, 4)
segPadding.PaddingTop = UDim.new(0, 4)
segPadding.PaddingBottom = UDim.new(0, 4)
segPadding.Parent = barOuter

local segments = {}
local segWidth = (BAR_WIDTH - 8 - (SEGMENT_GAP * (SEGMENT_COUNT - 1))) / SEGMENT_COUNT

for i = 1, SEGMENT_COUNT do
	local seg = Instance.new("Frame")
	seg.Name = "Segment" .. i
	seg.Size = UDim2.new(0, segWidth, 1, 0)
	seg.BackgroundColor3 = Color3.fromRGB(230, 40, 40)
	seg.BackgroundTransparency = 0
	seg.BorderSizePixel = 0
	seg.ZIndex = 4
	seg.LayoutOrder = i
	seg.Parent = barOuter

	local segCorner = Instance.new("UICorner")
	segCorner.CornerRadius = UDim.new(0, 2)
	segCorner.Parent = seg

	segments[i] = seg
end

local percentShadow = Instance.new("TextLabel")
percentShadow.Name = "PercentShadow"
percentShadow.Size = UDim2.new(0, 60, 1, 0)
percentShadow.Position = UDim2.new(0, 40 + BAR_WIDTH + 10 + SHADOW_OFFSET, 0.5, SHADOW_OFFSET)
percentShadow.AnchorPoint = Vector2.new(0, 0.5)
percentShadow.BackgroundTransparency = 1
percentShadow.Font = Enum.Font.Code
percentShadow.TextSize = 20
percentShadow.TextColor3 = Color3.fromRGB(0, 0, 0)
percentShadow.TextTransparency = 0.45
percentShadow.TextXAlignment = Enum.TextXAlignment.Left
percentShadow.Text = "100%"
percentShadow.ZIndex = 1
percentShadow.Parent = container

local percentLabel = Instance.new("TextLabel")
percentLabel.Name = "PercentText"
percentLabel.Size = UDim2.new(0, 60, 1, 0)
percentLabel.Position = UDim2.new(0, 40 + BAR_WIDTH + 10, 0.5, 0)
percentLabel.AnchorPoint = Vector2.new(0, 0.5)
percentLabel.BackgroundTransparency = 1
percentLabel.Font = Enum.Font.Code
percentLabel.TextSize = 20
percentLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
percentLabel.TextXAlignment = Enum.TextXAlignment.Left
percentLabel.Text = "100%"
percentLabel.ZIndex = 3
percentLabel.Parent = container

local function flashDamage()
	local flash = Instance.new("Frame")
	flash.Size = UDim2.new(1, 20, 1, 20)
	flash.Position = UDim2.new(0.5, 0, 0.5, 0)
	flash.AnchorPoint = Vector2.new(0.5, 0.5)
	flash.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
	flash.BackgroundTransparency = 0.4
	flash.BorderSizePixel = 0
	flash.ZIndex = 20
	flash.Parent = container

	TweenService:Create(flash, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
		BackgroundTransparency = 1
	}):Play()
	game.Debris:AddItem(flash, 0.35)
end

local shakeConnection = nil

local function shakeUI()
	if shakeConnection then
		shakeConnection:Disconnect()
		shakeConnection = nil
	end

	local duration = 0.35
	local elapsed = 0
	local posMagnitude = 10
	local rotMagnitude = 8

	shakeConnection = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= duration then
			container.Position = basePosition
			container.Rotation = 0
			if shakeConnection then
				shakeConnection:Disconnect()
				shakeConnection = nil
			end
			return
		end

		local decay = 1 - (elapsed / duration)
		local offsetX = (math.random() * 2 - 1) * posMagnitude * decay
		local offsetY = (math.random() * 2 - 1) * posMagnitude * decay
		local rot = (math.random() * 2 - 1) * rotMagnitude * decay

		container.Position = basePosition + UDim2.new(0, offsetX, 0, offsetY)
		container.Rotation = rot
	end)
end

local lastHealth = 100

local function updateHealth(humanoid)
	local health = math.max(humanoid.Health, 0)
	local maxHealth = math.max(humanoid.MaxHealth, 1)
	local pct = health / maxHealth

	local filledCount = math.ceil(pct * SEGMENT_COUNT)

	for i, seg in ipairs(segments) do
		if i <= filledCount and health > 0 then
			local color
			if pct > 0.5 then
				color = Color3.fromRGB(230, 40, 40)
			elseif pct > 0.25 then
				color = Color3.fromRGB(255, 170, 30)
			else
				color = Color3.fromRGB(255, 60, 60)
			end
			seg.BackgroundColor3 = color
		else
			seg.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
		end
	end

	percentLabel.Text = math.floor(pct * 100) .. "%"
	percentShadow.Text = percentLabel.Text

	local heartColor = pct <= 0.25 and Color3.fromRGB(255, 90, 90) or Color3.fromRGB(230, 40, 40)
	for _, px in ipairs(heartCells) do
		px.BackgroundColor3 = heartColor
	end

	if health < lastHealth then
		flashDamage()
		shakeUI()
	end

	lastHealth = health
end

local healthConnection = nil

local function onCharacterAdded(char)
	if healthConnection then
		healthConnection:Disconnect()
		healthConnection = nil
	end

	local humanoid = char:WaitForChild("Humanoid")
	lastHealth = humanoid.Health

	healthConnection = humanoid.HealthChanged:Connect(function()
		updateHealth(humanoid)
	end)

	updateHealth(humanoid)
end

if player.Character then
	onCharacterAdded(player.Character)
end
player.CharacterAdded:Connect(onCharacterAdded)]],
	[16] = [[
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")

local Player  = Players.LocalPlayer
local Camera  = workspace.CurrentCamera

local Character = Player.Character or Player.CharacterAdded:Wait()
local Humanoid  = Character:WaitForChild("Humanoid")
local RootPart  = Character:WaitForChild("HumanoidRootPart")

local CONFIG = {

	WalkBobHeight    = 0.009,
	WalkBobSide      = 0.05,
	WalkBobFreq      = 7,

	RunBobHeight     = 0.009,
	RunBobSide       = 0.05,
	RunBobFreq       = 15,

	CrouchBobHeight  = 0.009,
	CrouchBobSide    = 0.05,
	CrouchBobFreq    = 5,

	IdleSwayHeight   = 0.012,
	IdleSwayFreq     = 0.9,

	BobPitchScale    = 0.6,
	BobRollScale     = 0.8,

	StrafeSway       = 0.06,
	MaxStrafeSway    = 0.08,

	MouseTilt        = 0.18,
	MaxMouseTilt     = 3.5,

	LandingBob       = 0.18,
	LandingDuration  = 0.25,

	BobSmoothing     = 0.14,
	IdleSmoothing    = 0.025,
	SwaySmoothing    = 0.10,
	TiltSmoothing    = 0.18,
	ReturnSmoothing  = 0.08,

	SprintThreshold  = 20,
}

local bobTimer   = 0

local curBobY    = 0
local curBobX    = 0
local curIdleY   = 0
local curRollB   = 0
local curPitch   = 0
local curStrafeSway = 0
local curMouseTilt  = 0

local landingOffset  = 0
local wasOnGround    = true
local landingTimer   = 0

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function sign(x)
	return x > 0 and 1 or (x < 0 and -1 or 0)
end

RunService.RenderStepped:Connect(function(dt)
	if not RootPart or not Humanoid then return end
	if Humanoid.Health <= 0 then return end

	dt = math.min(dt, 0.1)

	local vel        = RootPart.Velocity
	local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local isOnGround = Humanoid.FloorMaterial ~= Enum.Material.Air
	local isCrouching = RootPart:GetAttribute("IsCrouching") or false
	local isMoving   = horizSpeed > 1.0
	local isSprinting = Humanoid.WalkSpeed >= CONFIG.SprintThreshold

	local targetHeight, targetSide, freq

	if not isMoving or not isOnGround then
		targetHeight = 0
		targetSide   = 0
		freq         = 0
	elseif isCrouching then
		targetHeight = CONFIG.CrouchBobHeight
		targetSide   = CONFIG.CrouchBobSide
		freq         = CONFIG.CrouchBobFreq
	elseif isSprinting then
		targetHeight = CONFIG.RunBobHeight
		targetSide   = CONFIG.RunBobSide
		freq         = CONFIG.RunBobFreq
	else
		targetHeight = CONFIG.WalkBobHeight
		targetSide   = CONFIG.WalkBobSide
		freq         = CONFIG.WalkBobFreq
	end

	if isMoving and isOnGround then
		bobTimer = bobTimer + dt * freq
	else

		bobTimer = bobTimer + dt * freq * 0.3
	end

	local rawBobY = math.sin(bobTimer) * targetHeight
	local rawBobX = math.cos(bobTimer * 0.5) * targetSide

	local bobAlpha = isMoving and isOnGround
		and (CONFIG.BobSmoothing * (dt * 60))
		or  (CONFIG.ReturnSmoothing * (dt * 60))

	curBobY = lerp(curBobY, rawBobY, math.min(bobAlpha, 1))
	curBobX = lerp(curBobX, rawBobX, math.min(bobAlpha, 1))

	local idleTarget = math.sin(tick() * CONFIG.IdleSwayFreq) * CONFIG.IdleSwayHeight
	curIdleY = lerp(curIdleY, idleTarget, CONFIG.IdleSmoothing * (dt * 60))

	local isNowOnGround = isOnGround
	if isNowOnGround and not wasOnGround then

		local fallSpeed = math.abs(math.min(vel.Y, 0))
		landingOffset = -math.min(fallSpeed * 0.012, CONFIG.LandingBob)
		landingTimer  = CONFIG.LandingDuration
	end
	wasOnGround = isNowOnGround

	if landingTimer > 0 then
		landingTimer = landingTimer - dt
		landingOffset = lerp(landingOffset, 0, (dt / CONFIG.LandingDuration) * 3)
	else
		landingOffset = 0
	end

	local localVel = Camera.CFrame:VectorToObjectSpace(Vector3.new(vel.X, 0, vel.Z))
	local strafeTarget = math.clamp(
		-localVel.X * CONFIG.StrafeSway,
		-CONFIG.MaxStrafeSway,
		CONFIG.MaxStrafeSway
	)
	curStrafeSway = lerp(curStrafeSway, strafeTarget, CONFIG.SwaySmoothing * (dt * 60))

	local mouseDelta  = UIS:GetMouseDelta()
	local tiltTarget  = math.clamp(
		mouseDelta.X * CONFIG.MouseTilt,
		-CONFIG.MaxMouseTilt,
		CONFIG.MaxMouseTilt
	)
	curMouseTilt = lerp(curMouseTilt, tiltTarget, CONFIG.TiltSmoothing * (dt * 60))

	local targetPitch = -curBobY * CONFIG.BobPitchScale
	curPitch = lerp(curPitch, targetPitch, math.min(CONFIG.BobSmoothing * (dt * 60), 1))

	local targetRollBob = curBobX * CONFIG.BobRollScale
	curRollB = lerp(curRollB, targetRollBob, math.min(CONFIG.BobSmoothing * (dt * 60), 1))

	local totalY = curBobY + curIdleY + landingOffset
	local totalX = curBobX

	local posOffset = CFrame.new(totalX, totalY, 0)

	local totalRoll = math.rad(
		curRollB * 8
			+ curStrafeSway * 15
		- curMouseTilt
	)
	local totalPitch = math.rad(curPitch * 6)

	local rotOffset = CFrame.Angles(totalPitch, 0, totalRoll)

	Camera.CFrame = Camera.CFrame * posOffset * rotOffset
end)

Player.CharacterAdded:Connect(function(newChar)
	Character = newChar
	Humanoid  = newChar:WaitForChild("Humanoid")
	RootPart  = newChar:WaitForChild("HumanoidRootPart")

	bobTimer      = 0
	curBobY       = 0
	curBobX       = 0
	curIdleY      = 0
	curRollB      = 0
	curPitch      = 0
	curStrafeSway = 0
	curMouseTilt  = 0
	landingOffset = 0
	wasOnGround   = true
	landingTimer  = 0
end)]],
	[17] = [[

local Players              = game:GetService("Players")
local RunService           = game:GetService("RunService")
local TweenService         = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local existing = playerGui:FindFirstChild("PixelStaminaGui")
if existing then existing:Destroy() end

local CONFIG = {

	MaxStamina       = 100,
	DrainRate        = 22,
	RegenRate        = 14,
	RegenDelay       = 1.2,
	MinStaminaSprint = 15,

	SprintSpeedThreshold = 20,

	SegmentCount = 10,
	BarWidth     = 220,
	BarHeight    = 22,
	SegmentGap   = 3,

	ColorFull      = Color3.fromRGB(80, 200, 120),
	ColorMid       = Color3.fromRGB(200, 220, 60),
	ColorLow       = Color3.fromRGB(220, 100, 40),
	ColorEmpty     = Color3.fromRGB(25, 25, 25),
	ColorExhausted = Color3.fromRGB(180, 60, 60),
}

local stamina     = CONFIG.MaxStamina
local exhausted   = false
local regenTimer  = 0

local screenGui = Instance.new("ScreenGui")
screenGui.Name           = "PixelStaminaGui"
screenGui.ResetOnSpawn   = false
screenGui.IgnoreGuiInset = true
screenGui.Parent         = playerGui

local basePosition = UDim2.new(0, 170, 1, -90)

local container = Instance.new("Frame")
container.Name                 = "StaminaContainer"
container.Size                 = UDim2.new(0, 40 + CONFIG.BarWidth + 70, 0, CONFIG.BarHeight + 10)
container.Position             = basePosition
container.AnchorPoint          = Vector2.new(0.5, 0.5)
container.BackgroundTransparency = 1
container.Parent               = screenGui

local SHADOW_OFFSET = 4

local barShadow = Instance.new("Frame")
barShadow.Size                   = UDim2.new(0, CONFIG.BarWidth, 0, CONFIG.BarHeight)
barShadow.Position               = UDim2.new(0, 40 + SHADOW_OFFSET, 0.5, SHADOW_OFFSET)
barShadow.AnchorPoint            = Vector2.new(0, 0.5)
barShadow.BackgroundColor3       = Color3.fromRGB(0, 0, 0)
barShadow.BackgroundTransparency = 0.55
barShadow.BorderSizePixel        = 0
barShadow.ZIndex                 = 1
barShadow.Parent                 = container

local barShadowCorner = Instance.new("UICorner")
barShadowCorner.CornerRadius = UDim.new(0, 3)
barShadowCorner.Parent = barShadow

local boltMatrix = {
	{0,0,1,1,1,0},
	{0,1,1,1,0,0},
	{1,1,1,1,1,0},
	{0,0,1,1,0,0},
	{0,1,1,0,0,0},
	{1,1,0,0,0,0},
}
local pixelSize = 4

local boltShadowHolder = Instance.new("Frame")
boltShadowHolder.Size                   = UDim2.new(0, 28, 0, 28)
boltShadowHolder.Position               = UDim2.new(0, 4 + SHADOW_OFFSET, 0.5, SHADOW_OFFSET)
boltShadowHolder.AnchorPoint            = Vector2.new(0, 0.5)
boltShadowHolder.BackgroundTransparency = 1
boltShadowHolder.ZIndex                 = 1
boltShadowHolder.Parent                 = container

for row = 1, #boltMatrix do
	for col = 1, #boltMatrix[row] do
		if boltMatrix[row][col] == 1 then
			local px = Instance.new("Frame")
			px.BackgroundColor3       = Color3.fromRGB(0, 0, 0)
			px.BackgroundTransparency = 0.55
			px.BorderSizePixel        = 0
			px.ZIndex                 = 1
			px.Size                   = UDim2.new(0, pixelSize, 0, pixelSize)
			px.Position               = UDim2.new(0, (col-1)*pixelSize, 0, (row-1)*pixelSize)
			px.Parent                 = boltShadowHolder
		end
	end
end

local boltHolder = Instance.new("Frame")
boltHolder.Size                   = UDim2.new(0, 28, 0, 28)
boltHolder.Position               = UDim2.new(0, 4, 0.5, 0)
boltHolder.AnchorPoint            = Vector2.new(0, 0.5)
boltHolder.BackgroundTransparency = 1
boltHolder.ZIndex                 = 3
boltHolder.Parent                 = container

local boltCells = {}
for row = 1, #boltMatrix do
	for col = 1, #boltMatrix[row] do
		if boltMatrix[row][col] == 1 then
			local px = Instance.new("Frame")
			px.BackgroundColor3 = CONFIG.ColorFull
			px.BorderSizePixel  = 0
			px.ZIndex           = 3
			px.Size             = UDim2.new(0, pixelSize, 0, pixelSize)
			px.Position         = UDim2.new(0, (col-1)*pixelSize, 0, (row-1)*pixelSize)
			px.Parent           = boltHolder
			table.insert(boltCells, px)
		end
	end
end

local barOuter = Instance.new("Frame")
barOuter.Size             = UDim2.new(0, CONFIG.BarWidth, 0, CONFIG.BarHeight)
barOuter.Position         = UDim2.new(0, 40, 0.5, 0)
barOuter.AnchorPoint      = Vector2.new(0, 0.5)
barOuter.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
barOuter.BorderSizePixel  = 0
barOuter.ZIndex           = 2
barOuter.Parent           = container

local barStroke = Instance.new("UIStroke")
barStroke.Color     = Color3.fromRGB(255, 255, 255)
barStroke.Thickness = 2
barStroke.Parent    = barOuter

local segLayout = Instance.new("UIListLayout")
segLayout.FillDirection       = Enum.FillDirection.Horizontal
segLayout.Padding             = UDim.new(0, CONFIG.SegmentGap)
segLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
segLayout.VerticalAlignment   = Enum.VerticalAlignment.Center
segLayout.SortOrder           = Enum.SortOrder.LayoutOrder
segLayout.Parent              = barOuter

local segPadding = Instance.new("UIPadding")
segPadding.PaddingLeft   = UDim.new(0, 4)
segPadding.PaddingRight  = UDim.new(0, 4)
segPadding.PaddingTop    = UDim.new(0, 4)
segPadding.PaddingBottom = UDim.new(0, 4)
segPadding.Parent        = barOuter

local segments = {}
local segWidth = (CONFIG.BarWidth - 8 - (CONFIG.SegmentGap * (CONFIG.SegmentCount - 1))) / CONFIG.SegmentCount

for i = 1, CONFIG.SegmentCount do
	local seg = Instance.new("Frame")
	seg.Name             = "StamSeg" .. i
	seg.Size             = UDim2.new(0, segWidth, 1, 0)
	seg.BackgroundColor3 = CONFIG.ColorFull
	seg.BorderSizePixel  = 0
	seg.ZIndex           = 4
	seg.LayoutOrder      = i
	seg.Parent           = barOuter

	local segCorner = Instance.new("UICorner")
	segCorner.CornerRadius = UDim.new(0, 2)
	segCorner.Parent = seg

	segments[i] = seg
end

local percentShadow = Instance.new("TextLabel")
percentShadow.Size                   = UDim2.new(0, 60, 1, 0)
percentShadow.Position               = UDim2.new(0, 40 + CONFIG.BarWidth + 10 + SHADOW_OFFSET, 0.5, SHADOW_OFFSET)
percentShadow.AnchorPoint            = Vector2.new(0, 0.5)
percentShadow.BackgroundTransparency = 1
percentShadow.Font                   = Enum.Font.Code
percentShadow.TextSize               = 18
percentShadow.TextColor3             = Color3.fromRGB(0, 0, 0)
percentShadow.TextTransparency       = 0.45
percentShadow.TextXAlignment         = Enum.TextXAlignment.Left
percentShadow.Text                   = "100%"
percentShadow.ZIndex                 = 1
percentShadow.Parent                 = container

local percentLabel = Instance.new("TextLabel")
percentLabel.Size                   = UDim2.new(0, 60, 1, 0)
percentLabel.Position               = UDim2.new(0, 40 + CONFIG.BarWidth + 10, 0.5, 0)
percentLabel.AnchorPoint            = Vector2.new(0, 0.5)
percentLabel.BackgroundTransparency = 1
percentLabel.Font                   = Enum.Font.Code
percentLabel.TextSize               = 18
percentLabel.TextColor3             = Color3.fromRGB(255, 255, 255)
percentLabel.TextXAlignment         = Enum.TextXAlignment.Left
percentLabel.Text                   = "100%"
percentLabel.ZIndex                 = 3
percentLabel.Parent                 = container

local exhaustFlashActive = false

local function flashExhausted()
	if exhaustFlashActive then return end
	exhaustFlashActive = true

	local originalColor     = barStroke.Color
	local originalThickness = barStroke.Thickness

	barStroke.Color     = Color3.fromRGB(255, 120, 0)
	barStroke.Thickness = 4

	TweenService:Create(barStroke, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {
		Color     = originalColor,
		Thickness = originalThickness
	}):Play()

	task.delay(0.55, function()
		exhaustFlashActive = false
	end)
end

local function updateStaminaUI()
	local pct         = math.clamp(stamina / CONFIG.MaxStamina, 0, 1)
	local filledCount = math.ceil(pct * CONFIG.SegmentCount)

	local segColor
	if exhausted then
		segColor = CONFIG.ColorExhausted
	elseif pct > 0.5 then
		segColor = CONFIG.ColorFull
	elseif pct > 0.25 then
		segColor = CONFIG.ColorMid
	else
		segColor = CONFIG.ColorLow
	end

	local iconColor = exhausted and CONFIG.ColorExhausted
		or (pct > 0.5 and CONFIG.ColorFull
			or (pct > 0.25 and CONFIG.ColorMid
				or CONFIG.ColorLow))

	for _, px in ipairs(boltCells) do
		px.BackgroundColor3 = iconColor
	end

	for i, seg in ipairs(segments) do
		if i <= filledCount and stamina > 0 then
			seg.BackgroundColor3 = segColor
		else
			seg.BackgroundColor3 = CONFIG.ColorEmpty
		end
	end

	local displayPct = math.floor(pct * 100)
	percentLabel.Text  = displayPct .. "%"
	percentShadow.Text = displayPct .. "%"
end

local barVisible     = true
local autoHideTimer  = 0

local function setBarVisible(visible)
	if barVisible == visible then return end
	barVisible = visible

	local elements = { barOuter, barShadow, percentLabel, percentShadow }
	for _, el in ipairs(elements) do
		TweenService:Create(el, TweenInfo.new(0.4), {
			BackgroundTransparency = visible and (el == barShadow and 0.55 or (el == barOuter and 0 or 1))
		}):Play()
		if el:IsA("TextLabel") then
			local baseTrans = el == percentLabel and 0 or 0.45
			TweenService:Create(el, TweenInfo.new(0.4), {
				TextTransparency = visible and baseTrans or 1
			}):Play()
		end
	end
	for _, seg in ipairs(segments) do
		TweenService:Create(seg, TweenInfo.new(0.4), {
			BackgroundTransparency = visible and 0 or 1
		}):Play()
	end
	for _, px in ipairs(boltCells) do
		TweenService:Create(px, TweenInfo.new(0.4), {
			BackgroundTransparency = visible and 0 or 1
		}):Play()
	end
end

local function getHumanoid()
	local char = player.Character
	if not char then return nil end
	return char:FindFirstChildOfClass("Humanoid")
end

local function getHRP()
	local char = player.Character
	if not char then return nil end
	return char:FindFirstChild("HumanoidRootPart")
end

RunService.Heartbeat:Connect(function(dt)
	local hum = getHumanoid()
	local hrp = getHRP()
	if not hum or not hrp then return end

	local _sprintFlag = hrp:GetAttribute("IsSprinting")
	local isActuallySprinting
	if _sprintFlag ~= nil then
		isActuallySprinting = (_sprintFlag == true) and hum.WalkSpeed >= CONFIG.SprintSpeedThreshold
	else
		isActuallySprinting = hum.WalkSpeed >= CONFIG.SprintSpeedThreshold
	end

	local vel        = hrp.Velocity
	local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local isMoving   = horizSpeed > 1.0

	if isActuallySprinting and isMoving then
		stamina    = math.max(stamina - CONFIG.DrainRate * dt, 0)
		regenTimer = CONFIG.RegenDelay

		if stamina <= 0 then
			exhausted = true
			hrp:SetAttribute("CanSprint", false)
			flashExhausted()

			hrp:SetAttribute("ForceStopSprint", true)
		end
	else

		if regenTimer > 0 then
			regenTimer = math.max(regenTimer - dt, 0)
		else
			if stamina < CONFIG.MaxStamina then
				stamina = math.min(stamina + CONFIG.RegenRate * dt, CONFIG.MaxStamina)
			end
		end

		if exhausted and stamina >= CONFIG.MinStaminaSprint then
			exhausted = false
			hrp:SetAttribute("CanSprint", true)
			hrp:SetAttribute("ForceStopSprint", false)
		end
	end

	updateStaminaUI()

	if stamina >= CONFIG.MaxStamina and not isActuallySprinting then
		autoHideTimer = autoHideTimer + dt
		if autoHideTimer >= 3.0 and barVisible then
			setBarVisible(false)
		end
	else
		autoHideTimer = 0
		if not barVisible then
			setBarVisible(true)
		end
	end
end)

local function onCharacterAdded(char)
	stamina    = CONFIG.MaxStamina
	exhausted  = false
	regenTimer = 0

	local hrp = char:WaitForChild("HumanoidRootPart")
	hrp:SetAttribute("CanSprint", true)
	hrp:SetAttribute("ForceStopSprint", false)

	updateStaminaUI()
end

if player.Character then
	onCharacterAdded(player.Character)
end
player.CharacterAdded:Connect(onCharacterAdded)]],
	[18] = [[

local player = game:GetService("Players").LocalPlayer
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local state = nil

local function setup(character)
	local RootPart = character:WaitForChild("HumanoidRootPart")

	local ViewModelTemplate = ReplicatedStorage:WaitForChild("ViewModel")
	local RayPartTemplate = ReplicatedStorage:WaitForChild("RayPart")

	local ViewModel = ViewModelTemplate:Clone()
	local ViewModelRoot = ViewModel:WaitForChild("HumanoidRootPart")
	local LeftLegClone = ViewModel:WaitForChild("Left Leg")
	local RightLegClone = ViewModel:WaitForChild("Right Leg")

	for _, child in ipairs(character:GetChildren()) do
		local n = child.Name
		if n == "ViewModel" or n == "LeftRay" or n == "RightRay" then
			pcall(function()
				child:Destroy()
			end)
		end
	end

	local LeftLeg = character:WaitForChild("Left Leg")
	local RightLeg = character:WaitForChild("Right Leg")

	local reanimateFolder = character:FindFirstChild("Model")
	if reanimateFolder then
		for _, n in ipairs({ "Left Leg", "Right Leg" }) do
			local p = reanimateFolder:FindFirstChild(n)
			if p and p:IsA("BasePart") then
				p.Transparency = 1
			end
		end
	end

	local LeftRay = RayPartTemplate:Clone()
	local RightRay = RayPartTemplate:Clone()

	local function WeldParts(part0, part1)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part0
		weld.Part1 = part1
		weld.Parent = part0
	end

	ViewModel.Parent = character

	for _, children in ipairs(ViewModel:GetChildren()) do
		if children:IsA("BasePart") then
			children.CanCollide = false
		end
	end

	ViewModel:PivotTo(RootPart.CFrame)

	LeftRay.Position = LeftLegClone.Position + Vector3.new(0, 0.5, 0)
	RightRay.Position = RightLegClone.Position + Vector3.new(0, 0.5, 0)
	LeftRay.Parent = character
	RightRay.Parent = character
	RightRay.Name = "RightRay"
	LeftRay.Name = "LeftRay"
	LeftLeg.Transparency = 1
	RightLeg.Transparency = 1
	WeldParts(LeftRay, RootPart)
	WeldParts(RightRay, RootPart)

	local function MatchToLegs()
		local charLeftLeg = character:FindFirstChild("Left Leg")
		local charRightLeg = character:FindFirstChild("Right Leg")
		local vmLeftLeg = ViewModel:FindFirstChild("Left Leg")
		local vmRightLeg = ViewModel:FindFirstChild("Right Leg")

		if charLeftLeg and charRightLeg and vmLeftLeg and vmRightLeg then
			vmLeftLeg.BrickColor = charLeftLeg.BrickColor
			vmRightLeg.BrickColor = charRightLeg.BrickColor

			local Pants = character:FindFirstChildOfClass("Pants")
			if Pants and ViewModel:FindFirstChild("Pants") then
				pcall(function()
					pcall(function() ViewModel.Pants.PantsTemplate = Pants.PantsTemplate end)
				end)
			end
		end
	end
	MatchToLegs()

	local function SendRay(start)
		local rayOrigin = start.Position
		local rayDirection = Vector3.new(0, -1.4, 0)

		local RayParams = RaycastParams.new()
		RayParams.FilterDescendantsInstances = {character, start}
		RayParams.FilterType = Enum.RaycastFilterType.Exclude
		RayParams.IgnoreWater = true

		local raycastResult = workspace:Raycast(rayOrigin, rayDirection, RayParams)
		if raycastResult then
			return raycastResult.Position.Y
		end
		return nil
	end

	local isLeftLegBeingAdjusted = false
	local isRightLegBeingAdjuted = false

	local function canMoveLeftLeg(leg)
		if leg == true and isRightLegBeingAdjuted == false then
			return true
		else
			return false
		end
	end
	local function canMoveRightLeg(leg)
		if leg == false and isLeftLegBeingAdjusted == false then
			return true
		else
			return false
		end
	end

	local function AdjustLegPosition(legClone, ray, initialOffset, isLeftLeg)
		local hitY = SendRay(ray)
		if isLeftLeg then
			if hitY and canMoveLeftLeg(isLeftLeg) then
				isLeftLegBeingAdjusted = true
				local forwardVector = RootPart.CFrame.LookVector
				local forwardDistance = 0.3
				local offsetPosition = forwardVector * forwardDistance

				local charLeg = character:FindFirstChild(legClone.Name)
				if not charLeg then return end
				local targetPosition = Vector3.new(charLeg.Position.X, hitY + 1, charLeg.Position.Z) + offsetPosition

				local targetOrientation = charLeg.CFrame - charLeg.Position
				legClone.CFrame = legClone.CFrame:Lerp(CFrame.new(targetPosition) * targetOrientation, 0.2)
			else
				local charLeg = character:FindFirstChild(legClone.Name)
				if not charLeg then return end
				local targetOrientation = charLeg.CFrame - charLeg.Position
				local targetPosition = Vector3.new(charLeg.Position.X, charLeg.Position.Y, charLeg.Position.Z)
				if isLeftLegBeingAdjusted == true then
					legClone.CFrame = legClone.CFrame:Lerp(CFrame.new(targetPosition) * targetOrientation, 0.2)
					isLeftLegBeingAdjusted = false
				else
					legClone.CFrame = CFrame.new(targetPosition) * targetOrientation
				end
			end
		else
			if hitY and canMoveRightLeg(isLeftLeg) then
				isRightLegBeingAdjuted = true

				local forwardVector = RootPart.CFrame.LookVector
				local forwardDistance = 0.3
				local offsetPosition = forwardVector * forwardDistance

				local charLeg = character:FindFirstChild(legClone.Name)
				if not charLeg then return end
				local targetPosition = Vector3.new(charLeg.Position.X, hitY + 1, charLeg.Position.Z) + offsetPosition

				local targetOrientation = charLeg.CFrame - charLeg.Position
				legClone.CFrame = legClone.CFrame:Lerp(CFrame.new(targetPosition) * targetOrientation, 0.2)
			else
				local charLeg = character:FindFirstChild(legClone.Name)
				if not charLeg then return end
				local targetOrientation = charLeg.CFrame - charLeg.Position
				local targetPosition = Vector3.new(charLeg.Position.X, charLeg.Position.Y, charLeg.Position.Z)
				if isRightLegBeingAdjuted == true then
					legClone.CFrame = legClone.CFrame:Lerp(CFrame.new(targetPosition) * targetOrientation, 0.2)
					isRightLegBeingAdjuted = false
				else
					legClone.CFrame = CFrame.new(targetPosition) * targetOrientation
				end
			end
		end
	end

	state = {
		character = character,
		rootPart = RootPart,
		viewModel = ViewModel,
		viewModelRoot = ViewModelRoot,
		leftLegClone = LeftLegClone,
		rightLegClone = RightLegClone,
		leftRay = LeftRay,
		rightRay = RightRay,
		adjust = AdjustLegPosition,
	}
end

local function teardown()
	if state then
		pcall(function()
			if state.viewModel then state.viewModel:Destroy() end
			if state.leftRay then state.leftRay:Destroy() end
			if state.rightRay then state.rightRay:Destroy() end
		end)
		state = nil
	end
end

RunService.RenderStepped:Connect(function()
	local s = state
	if not s then return end
	if not s.rootPart or s.rootPart.Parent == nil then return end

	s.viewModel:PivotTo(s.rootPart.CFrame)
	s.adjust(s.leftLegClone, s.leftRay, nil, true)
	s.adjust(s.rightLegClone, s.rightRay, nil, false)
end)

local pendingChar = nil

local function onCharacterAdded(character)

	if character == pendingChar then
		return
	end
	if state and state.character == character then
		return
	end
	pendingChar = character
	teardown()

	task.wait(1)
	if character ~= player.Character or pendingChar ~= character then
		pendingChar = nil
		return
	end
	local ok, err = pcall(setup, character)
	pendingChar = nil
	if not ok then
		__r6m_noop()
	end
end

if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end
player.CharacterAdded:Connect(onCharacterAdded)
]],
	[19] = [=[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterPlayer = game:GetService("StarterPlayer")

local DefaultWalkspeed = StarterPlayer.CharacterWalkSpeed
local MaxFPS = 1/30
local FootstepsPerSecond = 2.5
local MaxDistance = 250

local LocalPlayer = Players.LocalPlayer

local Modules = ReplicatedStorage:WaitForChild("Modules")
local FootstepModule = require(Modules:WaitForChild("FootstepModule"))

local FootstepsSoundGroup = SoundService:WaitForChild("Main").Character.Footsteps
local LandingSoundGroup = SoundService:WaitForChild("Main").Character.Landing
local JumpingSoundGroup = SoundService:WaitForChild("Main").Character.Jumping

local CachedFootsteps = FootstepModule:GetCached(FootstepsSoundGroup, "Footsteps")
local CachedLanding = FootstepModule:GetCached(LandingSoundGroup, "Landing")
local CachedJumping = FootstepModule:GetCached(JumpingSoundGroup, "Jumping")

local ValidStates = {
	Enum.HumanoidStateType.Running,
	Enum.HumanoidStateType.Climbing
}

local function GetRandomFromTable(Table:{any})
	return Table[math.random(#Table)]
end

local function PlayRandomSound(Directory:Folder,PlayAt:BasePart|Attachment,Speed:number)
	local Sound:Sound = GetRandomFromTable(Directory)

	if Sound.IsLoaded then
		Sound = Sound:Clone()
	else
		return
	end

	local IsBass = Sound:GetAttribute("IsBass")
	local DefaultPitch = Sound:GetAttribute("DefaultPitch")
	local DefaultVolume = Sound:GetAttribute("DefaultVolume")
	local DefaultRolloff = Sound:GetAttribute("DefaultRolloff")

	local Speed = Speed or 1
	local function influencemult(num,influence)
		return ((1-influence)+(num*influence))
	end
	local Pitch = DefaultPitch*(math.random(950,1050)/1000)*influencemult(Speed,0.5)
	local Volume = DefaultVolume*(IsBass and math.max((Speed-0.5),0.2) or Speed)
	local Rolloff = DefaultRolloff*influencemult(Speed,0.1)

	Sound.PlaybackSpeed *= Pitch
	Sound.Volume = Volume
	Sound.RollOffMinDistance = Rolloff

	Sound.Parent = PlayAt or SoundService

	Sound:Play()
	Sound.Ended:Once(function()
		Sound:Destroy()
	end)
end

local function OnCharacterAdded(Character:Model)
	if Character:GetAttribute("SetUp") then return end
	Character:SetAttribute("SetUp",true)

	if not Character:GetAttribute("Set") then
		Character:SetAttribute("Set","Default")
	end

	local Humanoid:Humanoid = Character:WaitForChild("Humanoid")
	local HRP = Character:WaitForChild("HumanoidRootPart")

	local Stride = "Left"
	local LastFloorRay = nil
	local LastRayFrame, LastLand = time(), time()
	local ElapsedSinceLastFootstep = 0

	local FootstepsDirectory, LandingDirectory, JumpingDirectory = CachedFootsteps[Character:GetAttribute("Set")], CachedLanding[Character:GetAttribute("Set")], CachedJumping[Character:GetAttribute("Set")]

	local Connection
	local Connections = {}

	local FootstepTimer = DefaultWalkspeed/FootstepsPerSecond
	local Velocity, MoveDirection, FloorMaterial, HumanoidState, LastFloorMaterial

	HumanoidState = Humanoid:GetState()

	local RayParams = RaycastParams.new()
	pcall(function() RayParams.CollisionGroup = "SoundRays" end)
	RayParams.IgnoreWater = true
	RayParams.RespectCanCollide = true
	RayParams.FilterDescendantsInstances = {workspace.CurrentCamera,Character}
	RayParams.FilterType = Enum.RaycastFilterType.Exclude

	local function IsWithinRange()
		if LocalPlayer.Character ~= Character and HRP and (HRP.Position-workspace.Camera.CFrame.Position).Magnitude > MaxDistance then return false end
		return true
	end

	local function Raycast(a,b)
		return workspace:Raycast(a,b,RayParams)
	end

	local function GetHipHeightFromHRP()
		return ((HRP.Size.Y/2)+(Humanoid.HipHeight+2)+2)
	end

	local function GetFloorMaterial()
		local ray = workspace:Raycast(HRP.Position, -HRP.CFrame.UpVector*GetHipHeightFromHRP(),RayParams)
		if ray and ray.Instance then
			__r6m_noop()
			return ray.Material
		end
	end

	local function UpdateCommon()
		local floorray = nil
		if time()-LastRayFrame >= MaxFPS then
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = {Character}
			floorray = Raycast(HRP.Position,-HRP.CFrame.UpVector*GetHipHeightFromHRP())
			LastFloorRay = floorray
			LastRayFrame = time()
		else
			floorray = LastFloorRay
		end
		local floor:BasePart = (floorray and floorray.Instance)
		if floor and floor:IsA("Terrain") then floor = nil end
		Velocity = floor and HRP.AssemblyLinearVelocity-floor:GetVelocityAtPosition(floorray.Position) or HRP.AssemblyLinearVelocity
		MoveDirection = Humanoid.MoveDirection
		LastFloorMaterial = FloorMaterial ~= Enum.Material.Air and FloorMaterial or LastFloorMaterial
		FloorMaterial = Humanoid.FloorMaterial
	end

	local function IsFooted()
		if (table.find(ValidStates,HumanoidState)) or (FloorMaterial and FloorMaterial ~= Enum.Material.Air) then
			return true
		end
	end

	local function MovingCheck()
		if MoveDirection.Magnitude > 0 then
			return true
		else
			return false
		end
	end

	local function GetFootstepSpeed()
		return (math.min(Velocity.Magnitude,DefaultWalkspeed*2)/DefaultWalkspeed)^1.01
	end

	local function UpdateTimestep(dt)
		ElapsedSinceLastFootstep += dt*math.max(Velocity.Magnitude,7)
	end

	local function step(MaterialSounds)
		local IsRight = Stride == "Right"
		local Speed = GetFootstepSpeed()
		PlayRandomSound(MaterialSounds,HRP,Speed*(IsRight and 1.05 or 0.95))
		if Character == LocalPlayer.Character then
			PlayRandomSound(FootstepsDirectory["Bass"],HRP,Speed)
		end
		ElapsedSinceLastFootstep = 0
	end

	local function Footstep()
		local IsClimbing = HumanoidState == Enum.HumanoidStateType.Climbing
		local Type = IsClimbing and "Ladder" or FootstepModule.MaterialMap[FloorMaterial]
		local MaterialSounds = FootstepsDirectory[Type]
		if MaterialSounds then
			step(MaterialSounds)
		end
	end

	local function Land(mat)
		local IsRight = Stride == "Right"
		local Speed = GetFootstepSpeed()
		local MaterialSounds = LandingDirectory[FootstepModule.MaterialMap[mat]] or LandingDirectory[FootstepModule.MaterialMap[FloorMaterial]]

		PlayRandomSound(MaterialSounds,HRP,Speed*(IsRight and 1.05 or 0.95))
		if Character == LocalPlayer.Character then
			PlayRandomSound(LandingDirectory["Bass"],HRP,Speed)
		end
	end

	local function Jump()
		local MaterialSounds = JumpingDirectory[FootstepModule.MaterialMap[FloorMaterial]]

		PlayRandomSound(MaterialSounds,HRP)
	end

	local function CanFootstep()
		return IsFooted() and Velocity.Magnitude > .1 and MovingCheck()
	end

	local function StateChanged(old,new)
		HumanoidState = new
		FloorMaterial = Humanoid.FloorMaterial

		if IsWithinRange() then

			if
				new == Enum.HumanoidStateType.Landed
				or
				(Character ~= LocalPlayer.Character
					and (FloorMaterial == Enum.Material.Air
					and new == Enum.HumanoidStateType.Running)
				)
			then
				if LastLand > time() then return end
				LastLand = time() + .1
				local materialToUse = GetFloorMaterial() or LastFloorMaterial or Humanoid.FloorMaterial
				if materialToUse == Enum.Material.Air then return end
				Land(materialToUse)

			elseif
				(Character == LocalPlayer.Character
					and new == Enum.HumanoidStateType.Jumping)
				or
				(Character ~= LocalPlayer.Character
					and new == Enum.HumanoidStateType.Freefall
					and old == Enum.HumanoidStateType.Running)
			then

				FloorMaterial = GetFloorMaterial() or Humanoid.FloorMaterial
				if FloorMaterial == Enum.Material.Air then return end
				Jump()
			end
		end
	end

	local function AttributeChanged(Attr)
		if Attr == "Set" then
			FootstepsDirectory = CachedFootsteps[Character:GetAttribute("Set")]
			LandingDirectory = CachedLanding[Character:GetAttribute("Set")]
			JumpingDirectory = CachedJumping[Character:GetAttribute("Set")]
		end
	end

	local function Initialize()
		table.insert(Connections,RunService.Heartbeat:Connect(function(dt)
			if not IsWithinRange() then return end

			UpdateCommon()
			if CanFootstep() then
				UpdateTimestep(dt)
				if ElapsedSinceLastFootstep >= FootstepTimer then
					Footstep()
				end
			end
		end))
		table.insert(Connections,Humanoid.StateChanged:Connect(StateChanged))
		table.insert(Connections,Character.AttributeChanged:Connect(AttributeChanged))

		local function destroy()
			for _, con in Connections do
				con:Disconnect()
			end
			Connections = nil
			ElapsedSinceLastFootstep = nil
			Stride = nil
			HumanoidState = nil
			HRP = nil
			Humanoid = nil
			Velocity = nil
			task.cancel(Connection)
		end

		table.insert(Connections,Humanoid.Died:Connect(destroy))
		table.insert(Connections,Character.Destroying:Connect(destroy))
	end

	Connection = task.spawn(Initialize)
end

local function OnPlayerAdded(Plr:Player)
	if Plr ~= LocalPlayer then return end
	Plr.CharacterAdded:Connect(OnCharacterAdded)
	if Plr.Character then
		OnCharacterAdded(Plr.Character)
	end
end

for _, plr in Players:GetPlayers() do
	OnPlayerAdded(plr)
end

Players.PlayerAdded:Connect(OnPlayerAdded)]=],
	[20] = [[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local deathEvent = ReplicatedStorage:WaitForChild("PlayerDied")
local whiteFadeInEvent = ReplicatedStorage:WaitForChild("WhiteFadeIn")
local whiteFadeOutEvent = ReplicatedStorage:WaitForChild("WhiteFadeOut")

local PIXEL_FONT = (function() local ok, f = pcall(function() return Font.fromName("PressStart2P") end) if ok then return f end return Font.fromEnum(Enum.Font.Code) end)()
local FADE_TIME = 1.1
local FROST_LEAD_TIME = 0
local FROST_TRAIL_TIME = 0

local FROST_GUI_NAME = "R6M_FrostVignette"
local FROST_FRAME_NAME = "Vignette"

local frostFrame = nil
local frostIsImage = false

task.spawn(function()
	local ok, frostGui = pcall(function()
		return playerGui:WaitForChild(FROST_GUI_NAME, 10)
	end)
	if ok and frostGui then
		local frame = frostGui:FindFirstChild(FROST_FRAME_NAME, true)
		if frame then
			frostFrame = frame
			frostIsImage = frame:IsA("ImageLabel") or frame:IsA("ImageButton")
		else
			__r6m_noop()
		end
	else
		__r6m_noop()
	end
end)

local colorCorrection = Instance.new("ColorCorrectionEffect")
colorCorrection.Name = "DeathColorCorrection"
colorCorrection.Saturation = 0
colorCorrection.Brightness = 0
colorCorrection.Contrast = 0
colorCorrection.Parent = Lighting

local blur = Instance.new("BlurEffect")
blur.Name = "DeathBlur"
blur.Size = 0
blur.Parent = Lighting

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "DeathScreenGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 1000
screenGui.Parent = playerGui

local overlay = Instance.new("Frame")
overlay.Name = "Overlay"
overlay.Size = UDim2.new(1, 0, 1, 0)
overlay.BackgroundColor3 = Color3.fromRGB(10, 5, 5)
overlay.BackgroundTransparency = 1
overlay.BorderSizePixel = 0
overlay.ZIndex = 5
overlay.Visible = false
overlay.Parent = screenGui

local function createBracket(cornerAnchor, posX, posY, flipX, flipY)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(0, 40, 0, 40)
	holder.Position = UDim2.new(posX, 0, posY, 0)
	holder.AnchorPoint = cornerAnchor
	holder.BackgroundTransparency = 1
	holder.ZIndex = 6
	holder.Parent = overlay

	local thickness = 6
	local length = 40

	local horiz = Instance.new("Frame")
	horiz.Size = UDim2.new(0, length, 0, thickness)
	horiz.Position = UDim2.new(0, 0, 0, 0)
	horiz.BackgroundColor3 = Color3.fromRGB(198, 40, 40)
	horiz.BorderSizePixel = 0
	horiz.BackgroundTransparency = 1
	horiz.ZIndex = 6
	horiz.Parent = holder

	local vert = Instance.new("Frame")
	vert.Size = UDim2.new(0, thickness, 0, length)
	vert.Position = UDim2.new(0, 0, 0, 0)
	vert.BackgroundColor3 = Color3.fromRGB(198, 40, 40)
	vert.BorderSizePixel = 0
	vert.BackgroundTransparency = 1
	vert.ZIndex = 6
	vert.Parent = holder

	if flipX then
		horiz.Position = UDim2.new(1, -length, 0, 0)
		vert.Position = UDim2.new(1, -thickness, 0, 0)
	end
	if flipY then
		horiz.Position = UDim2.new(horiz.Position.X.Scale, horiz.Position.X.Offset, 1, -thickness)
		vert.Position = UDim2.new(vert.Position.X.Scale, vert.Position.X.Offset, 1, -length)
	end

	return {horiz, vert}
end

local bracketParts = {}
for _, part in ipairs(createBracket(Vector2.new(0, 0), 0, 0, false, false)) do table.insert(bracketParts, part) end
for _, part in ipairs(createBracket(Vector2.new(1, 0), 1, 0, true, false)) do table.insert(bracketParts, part) end
for _, part in ipairs(createBracket(Vector2.new(0, 1), 0, 1, false, true)) do table.insert(bracketParts, part) end
for _, part in ipairs(createBracket(Vector2.new(1, 1), 1, 1, true, true)) do table.insert(bracketParts, part) end

local dripHolder = Instance.new("Frame")
dripHolder.Size = UDim2.new(1, 0, 0, 0)
dripHolder.BackgroundTransparency = 1
dripHolder.ZIndex = 6
dripHolder.Parent = overlay

local drips = {}
for i = 1, 14 do
	local drip = Instance.new("Frame")
	drip.Size = UDim2.new(0, 6, 0, 0)
	drip.Position = UDim2.new(math.random(1, 99) / 100, 0, 0, 0)
	drip.BackgroundColor3 = Color3.fromRGB(150, 15, 15)
	drip.BorderSizePixel = 0
	drip.ZIndex = 6
	drip.Parent = dripHolder
	table.insert(drips, drip)
end

local box = Instance.new("Frame")
box.Name = "PixelBox"
box.AnchorPoint = Vector2.new(0.5, 0.5)
box.Position = UDim2.new(0.5, 0, 0.5, 0)
box.Size = UDim2.new(0, 460, 0, 220)
box.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
box.BackgroundTransparency = 1
box.BorderSizePixel = 0
box.ZIndex = 7
box.Parent = overlay

local boxStroke = Instance.new("UIStroke")
boxStroke.Thickness = 4
boxStroke.Color = Color3.fromRGB(198, 40, 40)
boxStroke.Transparency = 1
boxStroke.Parent = box

local skullMatrix = {
	{0,0,1,1,1,1,0,0},
	{0,1,1,1,1,1,1,0},
	{1,1,2,1,1,2,1,1},
	{1,1,2,1,1,2,1,1},
	{1,1,1,1,1,1,1,1},
	{0,1,1,2,2,1,1,0},
	{0,0,1,1,1,1,0,0},
	{0,1,0,1,1,0,1,0},
}

local skullContainer = Instance.new("Frame")
skullContainer.Size = UDim2.new(0, 64, 0, 64)
skullContainer.Position = UDim2.new(0.5, 0, 0, 12)
skullContainer.AnchorPoint = Vector2.new(0.5, 0)
skullContainer.BackgroundTransparency = 1
skullContainer.ZIndex = 8
skullContainer.Parent = box

local skullPixels = {}
local PIXEL_SIZE = 8
for row = 1, #skullMatrix do
	for col = 1, #skullMatrix[row] do
		local value = skullMatrix[row][col]
		if value ~= 0 then
			local px = Instance.new("Frame")
			px.Size = UDim2.new(0, PIXEL_SIZE, 0, PIXEL_SIZE)
			px.Position = UDim2.new(0, (col - 1) * PIXEL_SIZE, 0, (row - 1) * PIXEL_SIZE)
			px.BorderSizePixel = 0
			px.ZIndex = 8
			px.BackgroundTransparency = 1
			if value == 1 then
				px.BackgroundColor3 = Color3.fromRGB(235, 235, 235)
			else
				px.BackgroundColor3 = Color3.fromRGB(198, 40, 40)
			end
			px.Parent = skullContainer
			table.insert(skullPixels, px)
		end
	end
end

local titleHolder = Instance.new("Frame")
titleHolder.Size = UDim2.new(1, -20, 0, 40)
titleHolder.Position = UDim2.new(0, 10, 0, 84)
titleHolder.BackgroundTransparency = 1
titleHolder.ZIndex = 8
titleHolder.Parent = box

local function makeTitleCopy(color, zIndex)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.FontFace = PIXEL_FONT
	label.Text = "YOU DIED"
	label.TextColor3 = color
	label.TextTransparency = 1
	label.TextSize = 26
	label.ZIndex = zIndex
	label.Parent = titleHolder
	return label
end

local cyanCopy = makeTitleCopy(Color3.fromRGB(60, 220, 255), 8)
local redCopy = makeTitleCopy(Color3.fromRGB(255, 50, 50), 8)
local mainCopy = makeTitleCopy(Color3.fromRGB(230, 230, 230), 9)

local countdownLabel = Instance.new("TextLabel")
countdownLabel.Size = UDim2.new(1, -20, 0, 20)
countdownLabel.Position = UDim2.new(0, 10, 0, 140)
countdownLabel.BackgroundTransparency = 1
countdownLabel.FontFace = PIXEL_FONT
countdownLabel.Text = "Respawning in 0..."
countdownLabel.TextColor3 = Color3.fromRGB(210, 210, 210)
countdownLabel.TextTransparency = 1
countdownLabel.TextSize = 12
countdownLabel.ZIndex = 8
countdownLabel.Parent = box

local deathsLabel = Instance.new("TextLabel")
deathsLabel.Size = UDim2.new(1, -20, 0, 20)
deathsLabel.Position = UDim2.new(0, 10, 0, 170)
deathsLabel.BackgroundTransparency = 1
deathsLabel.FontFace = PIXEL_FONT
deathsLabel.Text = "Deaths: 0"
deathsLabel.TextColor3 = Color3.fromRGB(150, 150, 150)
deathsLabel.TextTransparency = 1
deathsLabel.TextSize = 12
deathsLabel.ZIndex = 8
deathsLabel.Parent = box

local emberHolder = Instance.new("Frame")
emberHolder.Size = UDim2.new(1, 0, 1, 0)
emberHolder.BackgroundTransparency = 1
emberHolder.ZIndex = 6
emberHolder.Parent = overlay

local embersActive = false

local function startEmbers()
	embersActive = true
	task.spawn(function()
		while embersActive do
			local ember = Instance.new("Frame")
			local size = math.random(3, 6)
			ember.Size = UDim2.new(0, size, 0, size)
			ember.Position = UDim2.new(math.random(1, 99) / 100, 0, 1, 10)
			ember.BackgroundColor3 = Color3.fromRGB(255, math.random(90, 150), 30)
			ember.BorderSizePixel = 0
			ember.ZIndex = 6
			ember.Parent = emberHolder

			local riseDistance = math.random(150, 320)
			local duration = math.random(2, 4)

			local tween = TweenService:Create(ember, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
				Position = UDim2.new(ember.Position.X.Scale, 0, 1, -riseDistance),
				BackgroundTransparency = 1,
			})
			tween:Play()
			tween.Completed:Connect(function()
				ember:Destroy()
			end)

			task.wait(math.random(10, 25) / 100)
		end
	end)
end

local function stopEmbers()
	embersActive = false
end

local whiteFlash = Instance.new("Frame")
whiteFlash.Name = "WhiteFlash"
whiteFlash.Size = UDim2.new(1, 0, 1, 0)
whiteFlash.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
whiteFlash.BackgroundTransparency = 1
whiteFlash.BorderSizePixel = 0
whiteFlash.ZIndex = 9999
whiteFlash.Parent = screenGui

local function cameraShake(humanoid, duration, intensity)
	if not humanoid then return end
	task.spawn(function()
		local elapsed = 0
		while elapsed < duration and humanoid.Parent do
			local decay = 1 - (elapsed / duration)
			humanoid.CameraOffset = Vector3.new(
				(math.random() - 0.5) * intensity * decay,
				(math.random() - 0.5) * intensity * decay,
				0
			)
			elapsed += task.wait()
		end
		if humanoid.Parent then
			humanoid.CameraOffset = Vector3.new(0, 0, 0)
		end
	end)
end

local function glitchTitleReveal(duration)
	local elapsed = 0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= duration then
			conn:Disconnect()
			TweenService:Create(cyanCopy, TweenInfo.new(0.2), {TextTransparency = 1}):Play()
			TweenService:Create(redCopy, TweenInfo.new(0.2), {TextTransparency = 1}):Play()
			cyanCopy.Position = UDim2.new(0, 0, 0, 0)
			redCopy.Position = UDim2.new(0, 0, 0, 0)
			return
		end
		local jitter = math.max(0, 4 * (1 - elapsed / duration))
		cyanCopy.Position = UDim2.new(0, math.random(-jitter, jitter), 0, math.random(-jitter, jitter))
		redCopy.Position = UDim2.new(0, math.random(-jitter, jitter), 0, math.random(-jitter, jitter))
	end)
end

local function tweenFrost(transparency, duration, easingDirection)
	if not frostFrame then return end
	local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Quad, easingDirection)
	if frostIsImage then
		TweenService:Create(frostFrame, tweenInfo, {ImageTransparency = transparency}):Play()
	else
		TweenService:Create(frostFrame, tweenInfo, {BackgroundTransparency = transparency}):Play()
	end
end

local deathSound = script:WaitForChild("DeathSound")

local function playDeathSequence(deathScreenTime, deathCount)
	overlay.Visible = true
	deathsLabel.Text = "Deaths: " .. tostring(deathCount)

	if deathSound then
		deathSound:Stop()
		deathSound.TimePosition = 0
		deathSound:Play()
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChild("Humanoid")
	cameraShake(humanoid, 0.5, 0.35)

	TweenService:Create(colorCorrection, TweenInfo.new(0.6), {Saturation = -1, Brightness = -0.15, Contrast = 0.15}):Play()
	TweenService:Create(blur, TweenInfo.new(0.6), {Size = 18}):Play()

	local t1 = TweenInfo.new(0.5)
	TweenService:Create(overlay, t1, {BackgroundTransparency = 0.25}):Play()
	TweenService:Create(box, t1, {BackgroundTransparency = 0.05}):Play()
	TweenService:Create(boxStroke, t1, {Transparency = 0}):Play()
	TweenService:Create(countdownLabel, t1, {TextTransparency = 0}):Play()
	TweenService:Create(deathsLabel, t1, {TextTransparency = 0}):Play()

	skullContainer.Size = UDim2.new(0, 0, 0, 0)
	for _, px in ipairs(skullPixels) do
		TweenService:Create(px, TweenInfo.new(0.3), {BackgroundTransparency = 0}):Play()
	end
	TweenService:Create(skullContainer, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, 64, 0, 64)
	}):Play()

	for _, part in ipairs(bracketParts) do
		TweenService:Create(part, TweenInfo.new(0.4), {BackgroundTransparency = 0}):Play()
	end

	glitchTitleReveal(0.6)
	TweenService:Create(mainCopy, TweenInfo.new(0.3), {TextTransparency = 0}):Play()
	TweenService:Create(cyanCopy, TweenInfo.new(0.1), {TextTransparency = 0.3}):Play()
	TweenService:Create(redCopy, TweenInfo.new(0.1), {TextTransparency = 0.3}):Play()

	for _, drip in ipairs(drips) do
		task.delay(math.random(0, 40) / 100, function()
			TweenService:Create(drip, TweenInfo.new(math.random(8, 16) / 10, Enum.EasingStyle.Quad), {
				Size = UDim2.new(0, 6, 0, math.random(20, 90))
			}):Play()
		end)
	end

	startEmbers()

	task.spawn(function()
		local timeLeft = math.ceil(deathScreenTime)
		while timeLeft > 0 do
			countdownLabel.Text = "Respawning in " .. timeLeft .. "..."
			task.wait(1)
			timeLeft -= 1
		end
	end)

	task.spawn(function()
		task.wait(deathScreenTime - FADE_TIME - FROST_LEAD_TIME - 0.2)
		if deathSound and deathSound.Playing then
			local steps = 20
			local stepTime = (FADE_TIME + FROST_LEAD_TIME) / steps
			local startVolume = deathSound.Volume
			for i = 1, steps do
				if deathSound then
					deathSound.Volume = startVolume * (1 - (i / steps))
				end
				task.wait(stepTime)
			end
			if deathSound then
				deathSound:Stop()
				deathSound.Volume = startVolume
			end
		end
	end)
end

local function fadeToWhite()

	tweenFrost(0, FADE_TIME + FROST_LEAD_TIME, Enum.EasingDirection.In)

	task.wait(FROST_LEAD_TIME)

	local whiteTween = TweenService:Create(whiteFlash, TweenInfo.new(FADE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		BackgroundTransparency = 0
	})
	whiteTween:Play()
	whiteTween.Completed:Wait()

	stopEmbers()
	overlay.Visible = false
	overlay.BackgroundTransparency = 1
	box.BackgroundTransparency = 1
	boxStroke.Transparency = 1
	countdownLabel.TextTransparency = 1
	deathsLabel.TextTransparency = 1
	mainCopy.TextTransparency = 1
	cyanCopy.TextTransparency = 1
	redCopy.TextTransparency = 1
	for _, px in ipairs(skullPixels) do
		px.BackgroundTransparency = 1
	end
	for _, part in ipairs(bracketParts) do
		part.BackgroundTransparency = 1
	end
	for _, drip in ipairs(drips) do
		drip.Size = UDim2.new(0, 6, 0, 0)
	end

	colorCorrection.Saturation = 0
	colorCorrection.Brightness = 0
	colorCorrection.Contrast = 0
	blur.Size = 0
end

local function fadeFromWhite()

	TweenService:Create(whiteFlash, TweenInfo.new(FADE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1
	}):Play()

	task.spawn(function()
		task.wait(FROST_TRAIL_TIME)
		tweenFrost(1, FADE_TIME + 0.4, Enum.EasingDirection.Out)
	end)
end

deathEvent.Event:Connect(playDeathSequence)
whiteFadeInEvent.Event:Connect(fadeToWhite)
whiteFadeOutEvent.Event:Connect(fadeFromWhite)]],
	[21] = [[

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local CONFIG = {

	ImageId = "rbxassetid://176533208",

	MaxOpacity = 0.60,
	MinFlashOpacity = 0.45,
	FadeInTime = 0.08,
	HoldTime = 0.12,
	FadeOutTime = 0.9,
	DamageForFullFlash = 35,
}

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "DamageVignette"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 50
ScreenGui.Parent = PlayerGui

local Vignette = Instance.new("ImageLabel")
Vignette.Name = "DamageImage"
Vignette.AnchorPoint = Vector2.new(0.5, 0.5)
Vignette.Position = UDim2.new(0.5, 0, 0.5, 0)
Vignette.Size = UDim2.new(1.3, 0, 1.3, 0)
Vignette.BackgroundTransparency = 1
Vignette.Image = CONFIG.ImageId
Vignette.ImageColor3 = Color3.fromRGB(255, 0, 0)
Vignette.ImageTransparency = 1
Vignette.ScaleType = Enum.ScaleType.Stretch
Vignette.ZIndex = 50
Vignette.Parent = ScreenGui

local currentTween = nil
local fadeOutTween = nil
local currentOpacity = 0

local function setImageOpacity(opacity)
	opacity = math.clamp(opacity, 0, 1)
	local transparency = 1 - (opacity * CONFIG.MaxOpacity)
	Vignette.ImageTransparency = transparency
end

local function flashDamage(damageAmount)

	local hitStrength = math.clamp(damageAmount / CONFIG.DamageForFullFlash, 0, 1)
	hitStrength = math.max(hitStrength, CONFIG.MinFlashOpacity)

	local targetOpacity = math.clamp(currentOpacity + hitStrength, 0, 1)

	if currentTween then currentTween:Cancel() end
	if fadeOutTween then fadeOutTween:Cancel() end

	currentOpacity = targetOpacity
	local transparency = 1 - (targetOpacity * CONFIG.MaxOpacity)

	currentTween = TweenService:Create(
		Vignette,
		TweenInfo.new(CONFIG.FadeInTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ ImageTransparency = transparency }
	)
	currentTween:Play()

	currentTween.Completed:Connect(function()
		task.wait(CONFIG.HoldTime)

		fadeOutTween = TweenService:Create(
			Vignette,
			TweenInfo.new(CONFIG.FadeOutTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ ImageTransparency = 1 }
		)
		fadeOutTween:Play()

		fadeOutTween.Completed:Connect(function()
			currentOpacity = 0
		end)
	end)
end

local healthConnection = nil

local function onCharacterAdded(character)
	if healthConnection then
		healthConnection:Disconnect()
		healthConnection = nil
	end

	local humanoid = character:WaitForChild("Humanoid")
	local lastHealth = humanoid.Health

	currentOpacity = 0
	Vignette.ImageTransparency = 1
	if currentTween then currentTween:Cancel() end
	if fadeOutTween then fadeOutTween:Cancel() end

	healthConnection = humanoid.HealthChanged:Connect(function(newHealth)
		if newHealth < lastHealth then
			local damageTaken = lastHealth - newHealth
			flashDamage(damageTaken)
		end
		lastHealth = newHealth
	end)
end

if Player.Character then
	onCharacterAdded(Player.Character)
end
Player.CharacterAdded:Connect(onCharacterAdded)]],
	[22] = [[
local RunService = game:GetService('RunService')

local Player = game.Players.LocalPlayer
local Character = Player.Character
local Humanoid = Character:WaitForChild('Humanoid')
local HumanoidRootPart = Character:WaitForChild('HumanoidRootPart')
local Torso = Character:WaitForChild('Torso')

local RootJointOriginalC0 = HumanoidRootPart.RootJoint.C0
local NeckOriginalC0 = Torso.Neck.C0
local RightHipOriginalC0 = Torso['Right Hip'].C0
local LeftHipOriginalC0 = Torso['Left Hip'].C0

local PlayersTable = {}

local RangeOfMotion = 40
local RangeOfMotionTorso = 80 - RangeOfMotion
local RangeOfMotionXZ = RangeOfMotion / 140
local LerpSpeed = 0.005

local MIN_MOMENTUM = 0
local MAX_MOMENTUM = math.huge
local SMOOTH_SPEED = 5

local TILT_CONFIG = {
	Walk = {
		MOMENTUM_FACTOR = 0.020,
	},
	Sprint = {
		MOMENTUM_FACTOR = 0.007,
	},
	Crouch = {
		MOMENTUM_FACTOR = 0.025,
	},
}

local SPRINT_PUNCH_CONFIG = {
	PunchStrength = 0.6,
	DecaySpeed    = 4.0,
}

local SPRINT_SPEED_THRESHOLD = 20
local MOMENTUM_BLEND_SPEED   = 4

local PlayerTiltState = {}

RangeOfMotion      = math.rad(RangeOfMotion)
RangeOfMotionTorso = math.rad(RangeOfMotionTorso)

local localTiltState = nil

Humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
	if Humanoid.WalkSpeed >= SPRINT_SPEED_THRESHOLD then

		if localTiltState then
			localTiltState.punchAmount = SPRINT_PUNCH_CONFIG.PunchStrength
			localTiltState.punchActive = true
		end
	else

		if localTiltState then
			localTiltState.punchActive = false
			localTiltState.punchAmount = 0
		end
	end
end)

local function getTargetMomentumFactor(Humanoid, HumanoidRootPart)
	local isCrouching = HumanoidRootPart:GetAttribute("IsCrouching")
	local walkSpeed   = Humanoid.WalkSpeed

	if isCrouching then
		return TILT_CONFIG.Crouch.MOMENTUM_FACTOR
	elseif walkSpeed >= SPRINT_SPEED_THRESHOLD then
		return TILT_CONFIG.Sprint.MOMENTUM_FACTOR
	else
		return TILT_CONFIG.Walk.MOMENTUM_FACTOR
	end
end

local function Calculate(dt, HumanoidRootPart, Humanoid, Torso, tiltState, isLocalPlayer)

	if HumanoidRootPart:GetAttribute("CrawlLock") then
		return
	end

	if isLocalPlayer and tiltState.punchActive then
		tiltState.punchAmount = tiltState.punchAmount
			+ (0 - tiltState.punchAmount)
			* math.min(dt * SPRINT_PUNCH_CONFIG.DecaySpeed, 1)

		if math.abs(tiltState.punchAmount) < 0.0005 then
			tiltState.punchAmount = 0
			tiltState.punchActive = false
		end
	end

	local DirectionOfMovement = HumanoidRootPart.CFrame:VectorToObjectSpace(HumanoidRootPart.AssemblyLinearVelocity)
	DirectionOfMovement = Vector3.new(
		DirectionOfMovement.X / math.max(Humanoid.WalkSpeed, 0.01),
		0,
		DirectionOfMovement.Z / math.max(Humanoid.WalkSpeed, 0.01)
	)

	local XResult = (DirectionOfMovement.X * (RangeOfMotion - (math.abs(DirectionOfMovement.Z) * (RangeOfMotion / 2))))
	local XResultTorso = (DirectionOfMovement.X * (RangeOfMotionTorso - (math.abs(DirectionOfMovement.Z) * (RangeOfMotionTorso / 2))))
	local XResultXZ = (DirectionOfMovement.X * (RangeOfMotionXZ - (math.abs(DirectionOfMovement.Z) * (RangeOfMotionXZ / 2))))

	if DirectionOfMovement.Z > 0.1 then
		XResult      *= -1
		XResultTorso *= -1
		XResultXZ    *= -1
	end

	local targetMomentumFactor = getTargetMomentumFactor(Humanoid, HumanoidRootPart)
	local blendFactor = math.min(dt * MOMENTUM_BLEND_SPEED, 1)
	tiltState.currentMomentumFactor = tiltState.currentMomentumFactor
		+ (targetMomentumFactor - tiltState.currentMomentumFactor) * blendFactor

	local momentum = HumanoidRootPart.CFrame:VectorToObjectSpace(HumanoidRootPart.Velocity) * tiltState.currentMomentumFactor
	momentum = Vector3.new(
		math.clamp(math.abs(momentum.X), MIN_MOMENTUM, MAX_MOMENTUM),
		0,
		math.clamp(math.abs(momentum.Z), MIN_MOMENTUM, MAX_MOMENTUM)
	)

	local moveDirection = HumanoidRootPart.CFrame:VectorToObjectSpace(Humanoid.MoveDirection)

	local x = moveDirection.X * momentum.X
	local z = moveDirection.Z * momentum.Z

	local targetAngles = {-z, -x, 0}

	local smoothFactor = math.min(dt * SMOOTH_SPEED, 1)
	for i = 1, 3 do
		tiltState.currentAngles[i] = tiltState.currentAngles[i]
			+ (targetAngles[i] - tiltState.currentAngles[i]) * smoothFactor
	end

	local punchOffset = isLocalPlayer and (tiltState.punchAmount) or 0

	local tiltCFrame = CFrame.Angles(
		tiltState.currentAngles[1] + punchOffset,
		tiltState.currentAngles[2],
		tiltState.currentAngles[3]
	)

	local RootJointResult = RootJointOriginalC0 * CFrame.Angles(0, 0, -XResultTorso) * tiltCFrame

	local NeckResult = NeckOriginalC0 * CFrame.Angles(0, 0, XResultTorso) * CFrame.Angles(
		(-tiltState.currentAngles[1]) - (punchOffset * 0.35),
		0,
		-tiltState.currentAngles[3]
	)

	local RightHipResult = RightHipOriginalC0
		* CFrame.new(-XResultXZ, 0, -math.abs(XResultXZ) + math.abs(-XResultXZ))
		* CFrame.Angles(0, -XResult, 0)

	local LeftHipResult = LeftHipOriginalC0
		* CFrame.new(-XResultXZ, 0, -math.abs(-XResultXZ) + math.abs(-XResultXZ))
		* CFrame.Angles(0, -XResult, 0)

	local LerpTime = 1 - LerpSpeed ^ dt

	Torso['Right Hip'].C0          = Torso['Right Hip'].C0:Lerp(RightHipResult, LerpTime)
	Torso['Left Hip'].C0           = Torso['Left Hip'].C0:Lerp(LeftHipResult, LerpTime)
	HumanoidRootPart.RootJoint.C0  = HumanoidRootPart.RootJoint.C0:Lerp(RootJointResult, LerpTime)
	Torso.Neck.C0                  = Torso.Neck.C0:Lerp(NeckResult, LerpTime)
end

RunService.RenderStepped:Connect(function(dt)

	for _, p in game.Players:GetPlayers() do
		if p.Character == nil then continue end
		if table.find(PlayersTable, p) then continue end
		table.insert(PlayersTable, p)

		if not PlayerTiltState[p] then
			PlayerTiltState[p] = {
				currentAngles         = {0, 0, 0},
				currentMomentumFactor = TILT_CONFIG.Walk.MOMENTUM_FACTOR,
				punchAmount           = 0,
				punchActive           = false,
			}
		end

		if p == Player then
			localTiltState = PlayerTiltState[p]
		end
	end

	for i, p in pairs(PlayersTable) do

		if p == nil then
			table.remove(PlayersTable, i)
			continue
		end

		if game.Players:FindFirstChild(p.Name) == nil then
			PlayerTiltState[p] = nil
			table.remove(PlayersTable, i)
			continue
		end

		if p.Character == nil then
			table.remove(PlayersTable, i)
			continue
		end

		local hrp   = p.Character:FindFirstChild('HumanoidRootPart')
		local hum   = p.Character:FindFirstChild('Humanoid')
		local torso = p.Character:FindFirstChild('Torso')

		if hrp == nil or hum == nil or torso == nil then continue end

		if torso:FindFirstChild('Right Hip') == nil
			or torso:FindFirstChild('Left Hip') == nil
			or torso:FindFirstChild('Neck') == nil
			or hrp:FindFirstChild('RootJoint') == nil then
			continue
		end

		if not PlayerTiltState[p] then
			PlayerTiltState[p] = {
				currentAngles         = {0, 0, 0},
				currentMomentumFactor = TILT_CONFIG.Walk.MOMENTUM_FACTOR,
				punchAmount           = 0,
				punchActive           = false,
			}
		end

		pcall(Calculate, dt, hrp, hum, torso, PlayerTiltState[p], p == Player)
	end
end)]],
	[23] = [[

local Config = {
	MinDamageHeight = 4,
	HighFallThreshold = 15,

	DamageMultiplier = 1.5,

	NormalLandAnimStopTime = 0.6,
	SmallFallAnimStopTime = 0.5,
	LargeFallAnimStopTime = 1.5,

	ShortFallShakeMagnitude = 0.15,
	ShortFallShakeDuration = 0.35,

	baseShakeDuration = 0.3,
	baseShakeMagnitude = 0.2,
	maxShakeMagnitude = 2.0,
	maxShakeDuration = 0.7,
}

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FallDamageEvent = nil

local Player = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local Character = Player.Character or Player.CharacterAdded:Wait()
local Humanoid = Character:WaitForChild("Humanoid")
local HumanoidRootPart = Character:WaitForChild("HumanoidRootPart")

local animLong = Instance.new("Animation")
local animSmall = Instance.new("Animation")
local animNormal = Instance.new("Animation")

animLong.AnimationId = "rbxassetid://139926249685852"
animSmall.AnimationId = "rbxassetid://106589219571750"
animNormal.AnimationId = "rbxassetid://87548732833386"

local playFallAnim = __R6LoadAnimation(Humanoid, animLong)
local playLandAnim = __R6LoadAnimation(Humanoid, animSmall)
local playNormalAnim = __R6LoadAnimation(Humanoid, animNormal)

local soundLand = SoundService:WaitForChild("FallSounds"):WaitForChild("SmallFall")
local soundLargeFall = SoundService:WaitForChild("FallSounds"):WaitForChild("LargeFall")
local DustTemplate = ReplicatedStorage:WaitForChild("FallSystem"):WaitForChild("Dust")

local FOOT_OFFSET = Vector3.new(0, -3, 0)
local impactTemplate = script:FindFirstChild("LandingImpact")
local dustEmitter

if impactTemplate then
	local impactAttachment = impactTemplate:Clone()
	impactAttachment.Position = FOOT_OFFSET
	impactAttachment.Orientation = Vector3.new(-90, 0, 0)
	impactAttachment.Parent = HumanoidRootPart
	dustEmitter = impactAttachment:FindFirstChildWhichIsA("ParticleEmitter")
	if not dustEmitter then
		__r6m_noop()
	end
else
	__r6m_noop()
end

local isFalling = false
local previousHeight

local function calculateFallDamage(fallDistance)
	local damage = 0
	if fallDistance > Config.MinDamageHeight then
		damage = (fallDistance - Config.MinDamageHeight) * Config.DamageMultiplier
	end
	return math.floor(damage)
end

local function createImpactEffect(position)
	local dustEffect = DustTemplate:Clone()
	dustEffect.Parent = workspace
	dustEffect.Position = position
	dustEffect:FindFirstChild("Attachment"):FindFirstChild("Dust"):Emit(10)
	game.Debris:AddItem(dustEffect, 2)
end

local function shakeCamera(duration, magnitude)
	local startTime = tick()
	local noiseSpeed = 8
	local seedX = math.random(0, 1000)
	local seedY = math.random(0, 1000)
	local seedZ = math.random(0, 1000)

	local rotationMagnitude = math.min(magnitude * 1.2, 4)

	local connection
	connection = RunService.RenderStepped:Connect(function()
		local elapsed = tick() - startTime
		if elapsed < duration then
			local progress = elapsed / duration

			local fadeIn = math.min(elapsed / (duration * 0.15), 1)
			local fadeOut = (1 - progress) * (1 - progress)
			local envelope = fadeIn * fadeOut

			local intensity = magnitude * envelope
			local rotIntensity = rotationMagnitude * envelope

			local offsetX = (math.noise(elapsed * noiseSpeed, seedX, 0) * 2) * intensity
			local offsetY = (math.noise(elapsed * noiseSpeed, seedY, 0) * 2) * intensity
			local rotZ = (math.noise(elapsed * noiseSpeed, seedZ, 0) * 2) * rotIntensity

			Camera.CFrame = Camera.CFrame
				* CFrame.new(offsetX, offsetY, 0)
				* CFrame.Angles(0, 0, math.rad(rotZ))
		else
			connection:Disconnect()
		end
	end)
end

local function lerp(a, b, c)
	return a + (b - a) * c
end

local function bobbing(deltaTime)
	local func1, func2, func3, func4, val, val2 = 0, 0, 0, 0, 0, 0
	local int, int2 = 5, 5
	local vect3 = Vector3.new()
	vect3 = lerp(vect3, Camera.CFrame.LookVector, 0.125 * deltaTime)
	if Humanoid.Health <= 0 then return end
	local rootMagnitude = (HumanoidRootPart.Velocity * Vector3.new(1, 0, 1)).Magnitude
	local calcRootMagnitude = math.min(rootMagnitude, 25)
	if deltaTime > 1.5 then
		func1, func2 = 0, 0
	else
		func1 = lerp(func1, math.cos(tick() * 0.5 * math.random(5, 7.5)) * 0.1 * deltaTime, 0.05 * deltaTime)
		func2 = lerp(func2, math.cos(tick() * 0.5 * math.random(2.5, 5)) * 0.05 * deltaTime, 0.05 * deltaTime)
	end
	Camera.CFrame = Camera.CFrame *
		(CFrame.Angles(0, 0, math.rad(func3)) *
			CFrame.Angles(math.rad(func4 * deltaTime), math.rad(val * deltaTime), val2) *
			CFrame.Angles(0, 0, math.rad(func4 * deltaTime * (calcRootMagnitude / 5))) *
			CFrame.Angles(math.rad(func1), math.rad(func2), math.rad(func2 * 10)))
	val2 = math.clamp(lerp(val2, -Camera.CFrame:VectorToObjectSpace(HumanoidRootPart.Velocity / math.max(Humanoid.WalkSpeed, 0.01)).X * 0.04, 0.1 * deltaTime), -0.12, 0.1)
	func3 = lerp(func3, math.clamp(UserInputService:GetMouseDelta().X, -2.5, 2.5), 0.25 * deltaTime)
	func4 = lerp(func4, math.sin(tick() * int) / 5 * math.min(1, int2 / 10), 0.25 * deltaTime)
	val = lerp(val, rootMagnitude > 1 and math.cos(tick() * 0.5 * math.floor(int)) * (int / 200) or 0, 0.25 * deltaTime)
	int, int2 = rootMagnitude > 6 and 10 or 6, rootMagnitude > 6 and 9 or 7
end

Humanoid.StateChanged:Connect(function(_, state)
	if state == Enum.HumanoidStateType.Freefall then
		previousHeight = HumanoidRootPart.Position.Y
		isFalling = true
	elseif state == Enum.HumanoidStateType.Landed then
		if previousHeight then
			local currentHeight = HumanoidRootPart.Position.Y
			local fallDistance = previousHeight - currentHeight
			isFalling = false

			if fallDistance <= Config.MinDamageHeight then

				playNormalAnim:Play()
				if dustEmitter then
					dustEmitter:Emit(1)
				end
				task.wait(Config.NormalLandAnimStopTime)
				playNormalAnim:Stop()

			elseif fallDistance <= Config.HighFallThreshold then

				local shakeMagnitude = Config.ShortFallShakeMagnitude
				local shakeDuration = Config.ShortFallShakeDuration
				shakeCamera(shakeDuration, shakeMagnitude)

				Humanoid.WalkSpeed, Humanoid.JumpPower = 0, 0
				soundLand:Play()
				playLandAnim:Play()
				createImpactEffect(HumanoidRootPart.Position)
				task.wait(Config.SmallFallAnimStopTime)
				playLandAnim:Stop()
				Humanoid.WalkSpeed, Humanoid.JumpPower = 16, 50

			else

				local shakeMagnitude = math.min(Config.baseShakeMagnitude + fallDistance / 10, Config.maxShakeMagnitude)
				local shakeDuration = math.min(Config.baseShakeDuration + fallDistance / 50, Config.maxShakeDuration)
				shakeCamera(shakeDuration, shakeMagnitude)

				soundLargeFall:Play()
				playFallAnim:Play()
				Humanoid.WalkSpeed, Humanoid.JumpPower = 0, 0
				createImpactEffect(HumanoidRootPart.Position)

				local fallDamage = calculateFallDamage(fallDistance)
				if fallDamage > 0 then

				end

				task.wait(Config.LargeFallAnimStopTime)
				playFallAnim:Stop()
				Humanoid.WalkSpeed, Humanoid.JumpPower = 16, 50
			end
		end
	end
end)

RunService.RenderStepped:Connect(function(deltaTime)
	bobbing(deltaTime)
end)]],
	[24] = [[

require(script:WaitForChild("SmoothShiftLock"));]],
	[25] = [[

local SmoothShiftLock = {};
SmoothShiftLock.__index = SmoothShiftLock;

local Workspace = game:GetService("Workspace");
local Players = game:GetService("Players");
local RunService = game:GetService("RunService");
local ContextActionService = game:GetService("ContextActionService");
local UserInputService = game:GetService("UserInputService");

local Maid = require(script:WaitForChild("Maid"));
local Spring = require(script:WaitForChild("Spring"));

local LocalPlayer = Players.LocalPlayer;
local PlayerMouse = LocalPlayer:GetMouse();
local Camera = Workspace.CurrentCamera;

local Config = {
	MOBILE_SUPPORT              = false,
	SMOOTH_CHARACTER_ROTATION   = true,
	CHARACTER_ROTATION_SPEED    = 3,
	TRANSITION_SPRING_DAMPER    = 0.7,
	CAMERA_TRANSITION_IN_SPEED  = 10,
	CAMERA_TRANSITION_OUT_SPEED = 14,
	LOCKED_CAMERA_OFFSET        = Vector3.new(1.75, 0.25, 0),
	LOCKED_MOUSE_ICON           =
		"rbxasset://textures/MouseLockedCursor.png",
	SHIFT_LOCK_KEYBINDS         =
		{Enum.KeyCode.LeftControl,}
};

function SmoothShiftLock.new()
	local self = setmetatable({}, SmoothShiftLock);

	self._runtimeMaid = Maid.new();
	self._shiftlockMaid = Maid.new();
	self._cameraOffsetSpring = Spring.new(Vector3.new(0, 0, 0));
	self._cameraOffsetSpring.Damper = Config.TRANSITION_SPRING_DAMPER;

	self.Enabled = false;

	self:Enable();

	return self;
end;

function SmoothShiftLock:Enable()
	self:_refreshCharacterVariables();
	self._runtimeMaid:GiveTask(LocalPlayer.CharacterAdded:Connect(function()
		self:_refreshCharacterVariables();

		if self.Enabled then
			self._shiftlockMaid:DoCleaning();
			self.Enabled = false;
			self.Humanoid.AutoRotate = true;
			self:_updateMouseState();
			self:_updateMouseIcon();
			self:_transitionLockOffset();
		end;
	end));

	ContextActionService:BindActionAtPriority("ShiftLockSwitchAction", function(Name, State, Input)
		return self:_doShiftLockSwitch(Name, State, Input);
	end, Config.MOBILE_SUPPORT, Enum.ContextActionPriority.Medium.Value, unpack(Config.SHIFT_LOCK_KEYBINDS));

	self._runtimeMaid:GiveTask(RunService.RenderStepped:Connect(function()
		if self.Head.LocalTransparencyModifier > 0.6 then return; end;

		local CameraCFrame = Camera.CoordinateFrame;
		local Distance = (self.Head.Position - CameraCFrame.p).magnitude;

		if Distance > 1 then
			Camera.CFrame = (Camera.CFrame * CFrame.new(self._cameraOffsetSpring.Position));
			if self.Enabled and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
				self:_updateMouseState();
			end;
		end;
	end));
end;

function SmoothShiftLock:Disable()
	self._runtimeMaid:DoCleaning();
	self._shiftlockMaid:DoCleaning();

	ContextActionService:UnbindAction("ShiftLockSwitchAction");
end;

function SmoothShiftLock:_refreshCharacterVariables()
	self.Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait();
	self.RootPart = self.Character:WaitForChild("HumanoidRootPart");
	self.Humanoid = self.Character:WaitForChild("Humanoid");
	self.Head = self.Character:WaitForChild("Head");
end;

function SmoothShiftLock:_doShiftLockSwitch(_, State: Enum.UserInputState)
	if State == Enum.UserInputState.Begin then
		self:ToggleShiftLock();
		return Enum.ContextActionResult.Sink;
	end;

	return Enum.ContextActionResult.Pass;
end;

function SmoothShiftLock:_updateMouseState()
	UserInputService.MouseBehavior = (self.Enabled and Enum.MouseBehavior.LockCenter) or Enum.MouseBehavior.Default;
end;

function SmoothShiftLock:_updateMouseIcon()
	PlayerMouse.Icon = (self.Enabled and Config.LOCKED_MOUSE_ICON :: string) or "";
end;

function SmoothShiftLock:_transitionLockOffset()
	if self.Enabled then
		self._cameraOffsetSpring.Speed = Config.CAMERA_TRANSITION_IN_SPEED;
		self._cameraOffsetSpring.Target = Config.LOCKED_CAMERA_OFFSET;
	else
		self._cameraOffsetSpring.Speed = Config.CAMERA_TRANSITION_OUT_SPEED;
		self._cameraOffsetSpring.Target = Vector3.new(0, 0, 0);
	end;
end;

function SmoothShiftLock:IsEnabled(): boolean
	return self.Enabled;
end;

function SmoothShiftLock:ToggleShiftLock(Enable: boolean?)
	if Enable ~= nil then
		self.Enabled = Enable;
	else
		self.Enabled = not self.Enabled;
	end;

	self:_updateMouseState();
	self:_updateMouseIcon();
	self:_transitionLockOffset();
	if self.Enabled then
		self._shiftlockMaid:GiveTask(RunService.RenderStepped:Connect(function(Delta: number)
			if (self.Humanoid and self.RootPart) then
				self.Humanoid.AutoRotate = not self.Enabled;
			end;

			if self.RootPart:GetAttribute("CrawlLock") then return; end;

			if self.Humanoid.Sit then return; end;
			if Config.SMOOTH_CHARACTER_ROTATION then
				local x, y, z = Camera.CFrame:ToOrientation();
				self.RootPart.CFrame = self.RootPart.CFrame:Lerp(CFrame.new(self.RootPart.Position) * CFrame.Angles(0, y, 0), Delta * 5 * Config.CHARACTER_ROTATION_SPEED);
			else
				local x, y, z = Camera.CFrame:ToOrientation();
				self.RootPart.CFrame = CFrame.new(self.RootPart.Position) * CFrame.Angles(0, y, 0);
			end;
		end));
	else
		self.Humanoid.AutoRotate = true;
		self._shiftlockMaid:DoCleaning();
	end;
end;

return SmoothShiftLock.new();]],
	[26] = [[

local Maid = {}
Maid.ClassName = "Maid"

function Maid.new()
	return setmetatable({
		_tasks = {}
	}, Maid)
end

function Maid.isMaid(value)
	return type(value) == "table" and value.ClassName == "Maid"
end

function Maid:__index(index)
	if Maid[index] then
		return Maid[index]
	else
		return self._tasks[index]
	end
end

function Maid:__newindex(index, newTask)
	if Maid[index] ~= nil then
		error(("Cannot use '%s' as a Maid key"):format(tostring(index)), 2)
	end

	local tasks = self._tasks
	local oldTask = tasks[index]

	if oldTask == newTask then
		return
	end

	tasks[index] = newTask

	if oldTask then
		if type(oldTask) == "function" then
			oldTask()
		elseif type(oldTask) == "thread" then
			task.cancel(oldTask)
		elseif typeof(oldTask) == "RBXScriptConnection" then
			oldTask:Disconnect()
		elseif oldTask.Destroy then
			oldTask:Destroy()
		end
	end
end

function Maid:GiveTask(task)
	if not task then
		error("Task cannot be false or nil", 2)
	end

	local taskId = #self._tasks+1
	self[taskId] = task

	if type(task) == "table" and (not task.Destroy) then
		__r6m_noop()
	end

	return taskId
end

function Maid:GivePromise(promise)
	if not promise:IsPending() then
		return promise
	end

	local newPromise = promise.resolved(promise)
	local id = self:GiveTask(newPromise)

	newPromise:Finally(function()
		self[id] = nil
	end)

	return newPromise
end

function Maid:DoCleaning()
	local tasks = self._tasks

	for index, job in pairs(tasks) do
		if typeof(job) == "RBXScriptConnection" then
			tasks[index] = nil
			job:Disconnect()
		end
	end

	local index, job = next(tasks)
	while job ~= nil do
		tasks[index] = nil
		if type(job) == "function" then
			job()
		elseif type(job) == "thread" then
			task.cancel(job)
		elseif typeof(job) == "RBXScriptConnection" then
			job:Disconnect()
		elseif job.Destroy then
			job:Destroy()
		end
		index, job = next(tasks)
	end
end

Maid.Destroy = Maid.DoCleaning

return Maid
]],
	[27] = [[

local Spring = {}

function Spring.new(initial, clock)
	local target = initial or 0
	clock = clock or os.clock
	return setmetatable({
		_clock = clock;
		_time0 = clock();
		_position0 = target;
		_velocity0 = 0*target;
		_target = target;
		_damper = 1;
		_speed = 1;
	}, Spring)
end

function Spring:Impulse(velocity)
	self.Velocity = self.Velocity + velocity
end

function Spring:TimeSkip(delta)
	local now = self._clock()
	local position, velocity = self:_positionVelocity(now+delta)
	self._position0 = position
	self._velocity0 = velocity
	self._time0 = now
end

function Spring:__index(index)
	if Spring[index] then
		return Spring[index]
	elseif index == "Value" or index == "Position" or index == "p" then
		local position, _ = self:_positionVelocity(self._clock())
		return position
	elseif index == "Velocity" or index == "v" then
		local _, velocity = self:_positionVelocity(self._clock())
		return velocity
	elseif index == "Target" or index == "t" then
		return self._target
	elseif index == "Damper" or index == "d" then
		return self._damper
	elseif index == "Speed" or index == "s" then
		return self._speed
	elseif index == "Clock" then
		return self._clock
	else
		error(("%q is not a valid member of Spring"):format(tostring(index)), 2)
	end
end

function Spring:__newindex(index, value)
	local now = self._clock()

	if index == "Value" or index == "Position" or index == "p" then
		local _, velocity = self:_positionVelocity(now)
		self._position0 = value
		self._velocity0 = velocity
		self._time0 = now
	elseif index == "Velocity" or index == "v" then
		local position, _ = self:_positionVelocity(now)
		self._position0 = position
		self._velocity0 = value
		self._time0 = now
	elseif index == "Target" or index == "t" then
		local position, velocity = self:_positionVelocity(now)
		self._position0 = position
		self._velocity0 = velocity
		self._target = value
		self._time0 = now
	elseif index == "Damper" or index == "d" then
		local position, velocity = self:_positionVelocity(now)
		self._position0 = position
		self._velocity0 = velocity
		self._damper = value
		self._time0 = now
	elseif index == "Speed" or index == "s" then
		local position, velocity = self:_positionVelocity(now)
		self._position0 = position
		self._velocity0 = velocity
		self._speed = value < 0 and 0 or value
		self._time0 = now
	elseif index == "Clock" then
		local position, velocity = self:_positionVelocity(now)
		self._position0 = position
		self._velocity0 = velocity
		self._clock = value
		self._time0 = value()
	else
		error(("%q is not a valid member of Spring"):format(tostring(index)), 2)
	end
end

function Spring:_positionVelocity(now)
	local p0 = self._position0
	local v0 = self._velocity0
	local p1 = self._target
	local d = self._damper
	local s = self._speed

	local t = s*(now - self._time0)
	local d2 = d*d

	local h, si, co
	if d2 < 1 then
		h = math.sqrt(1 - d2)
		local ep = math.exp(-d*t)/h
		co, si = ep*math.cos(h*t), ep*math.sin(h*t)
	elseif d2 == 1 then
		h = 1
		local ep = math.exp(-d*t)/h
		co, si = ep, ep*t
	else
		h = math.sqrt(d2 - 1)
		local u = math.exp((-d + h)*t)/(2*h)
		local v = math.exp((-d - h)*t)/(2*h)
		co, si = u + v, u - v
	end

	local a0 = h*co + d*si
	local a1 = 1 - (h*co + d*si)
	local a2 = si/s

	local b0 = -s*si
	local b1 = s*si
	local b2 = h*co - d*si

	return
		a0*p0 + a1*p1 + a2*v0,
		b0*p0 + b1*p1 + b2*v0
end

return Spring]],
	[28] = [[
local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS          = game:GetService("UserInputService")

local plr       = Players.LocalPlayer
local Character = plr.Character or plr.CharacterAdded:Wait()
local Humanoid  = Character:WaitForChild("Humanoid")
local RootPart  = Character:WaitForChild("HumanoidRootPart")
local Camera    = workspace.CurrentCamera

local PlayerGui   = plr:WaitForChild("PlayerGui")
local VignetteGui = PlayerGui:WaitForChild("R6M_Vignette")

VignetteGui.IgnoreGuiInset = true

local VignetteElement = VignetteGui:FindFirstChildWhichIsA("ImageLabel")
	or VignetteGui:FindFirstChildWhichIsA("Frame")

if not VignetteElement then
	__r6m_noop()
end

if VignetteElement then
	VignetteElement.AnchorPoint = Vector2.new(0, 0)
	VignetteElement.Position    = UDim2.new(0, 0, 0, 0)
	VignetteElement.Size        = UDim2.new(1, 0, 1, 0)

	if VignetteElement:IsA("ImageLabel") then
		VignetteElement.ImageTransparency = 1
	else
		VignetteElement.BackgroundTransparency = 1
	end
end

local vignetteTween = nil

local CONFIG = {
	NormalSpeed  = 12,
	SprintSpeed  = 27,
	CrouchSpeed  = 6,
	CrawlSpeed   = 3,

	WalkAnimSpeed        = 0.8,
	RunAnimSpeed         = 1.4,
	CrouchIdleAnimSpeed  = 1.0,
	CrouchWalkAnimSpeed  = 1.0,
	CrawlIdleAnimSpeed   = 1.0,
	CrawlWalkAnimSpeed   = 1.0,

	DefaultFOV   = 70,
	SprintFOV    = 90,
	CrouchFOV    = 62,
	CrawlFOV     = 55,

	SprintFOVTime  = 0.35,
	CrouchFOVTime  = 0.4,
	CrawlFOVTime   = 0.4,
	DefaultFOVTime = 0.5,

	CrouchCamOffset = -1.5,
	CrawlCamOffset  = -2.8,

	CrouchCooldown  = 0.2,
	CrawlCooldown   = 0.2,
	MaxFreefallTime = 0.5,

	VignetteVisible     = 0.3,
	VignetteCrawl       = 0.55,
	VignetteFadeInTime  = 0.4,
	VignetteFadeOutTime = 0.4,

	CrouchKey  = Enum.KeyCode.C,
	CrawlKey   = Enum.KeyCode.Z,
	SprintKeys = {
		Enum.KeyCode.LeftShift,
		Enum.KeyCode.RightShift,
	},
}

local isCrouching       = false
local isCrawling        = false
local isTransitioning   = false
local isSprinting       = false
local sprintKeyHeld     = false
local sprintExhaustedLock = false
local crouchDebounce    = true
local crawlDebounce     = true
local isOnGround        = true
local notMoving         = true
local freefallTimer     = 0
local fovTween          = nil
local currentCrouchAnim = nil
local currentCrawlAnim  = nil

local Animator = Humanoid:FindFirstChildOfClass("Animator")
	or Instance.new("Animator", Humanoid)

local function safeLoadAnim(animName)
	if __R6CustomAnim then
		local __custom = __R6CustomAnim(animName)
		if __custom then return __custom end
	end
	local animObj = script:FindFirstChild(animName)
	if not animObj then
		__r6m_noop()
		return nil
	end
	local ok, track = pcall(function()
		return Animator:LoadAnimation(animObj)
	end)
	if ok then return track end
	return nil
end

local CrouchIdle    = safeLoadAnim("Crouching")
local CrouchWalk    = safeLoadAnim("CrouchWalk")
local CrouchToCrawl = safeLoadAnim("CrouchToCrawl")
local CrawlIdle     = safeLoadAnim("CrawlIdle")
local CrawlWalk     = safeLoadAnim("CrawlWalk")
local CrawlToCrouch = safeLoadAnim("CrawlToCrouch")

if CrawlIdle then CrawlIdle.Looped = true end
if CrawlWalk then CrawlWalk.Looped = true end
if CrouchToCrawl then CrouchToCrawl.Looped = false end
if CrawlToCrouch then CrawlToCrouch.Looped = false end

local function getIKParts()
	local vm = Character:FindFirstChild("ViewModel")
	if not vm then return nil end

	local vmLeft  = vm:FindFirstChild("Left Leg")
	local vmRight = vm:FindFirstChild("Right Leg")
	local realLeft  = Character:FindFirstChild("Left Leg")
	local realRight = Character:FindFirstChild("Right Leg")

	return vmLeft, vmRight, realLeft, realRight
end

local ikCurrentlyDisabled = false

local function setIKFeetEnabled(enabled)
	local vmLeft, vmRight, realLeft, realRight = getIKParts()

	if enabled then
		if vmLeft then vmLeft.Transparency = 0 end
		if vmRight then vmRight.Transparency = 0 end
		if realLeft then realLeft.Transparency = 1 end
		if realRight then realRight.Transparency = 1 end
		ikCurrentlyDisabled = false
	else
		if vmLeft then vmLeft.Transparency = 1 end
		if vmRight then vmRight.Transparency = 1 end
		if realLeft then realLeft.Transparency = 0 end
		if realRight then realRight.Transparency = 0 end
		ikCurrentlyDisabled = true
	end
end

local function setCrawlLock(locked)
	RootPart:SetAttribute("CrawlLock", locked)
end

local function tweenFOV(target, duration)
	if fovTween then fovTween:Cancel() end
	fovTween = TweenService:Create(
		Camera,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ FieldOfView = target }
	)
	fovTween:Play()
end

local function tweenCamOffset(y, duration)
	TweenService:Create(
		Humanoid,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CameraOffset = Vector3.new(0, y, 0) }
	):Play()
end

local function setVignette(targetTransparency, duration)
	if not VignetteElement then return end
	if vignetteTween then
		vignetteTween:Cancel()
		vignetteTween = nil
	end

	local prop
	if VignetteElement:IsA("ImageLabel") then
		prop = { ImageTransparency = targetTransparency }
	else
		prop = { BackgroundTransparency = targetTransparency }
	end

	vignetteTween = TweenService:Create(
		VignetteElement,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		prop
	)
	vignetteTween:Play()
end

local SPEED_FLOOR = 0.001

local function safeSetSpeed(speed)
	Humanoid.WalkSpeed = math.max(speed, SPEED_FLOOR)
end

local function applySpeed()
	if isTransitioning then
		safeSetSpeed(SPEED_FLOOR)
	elseif isCrawling then
		safeSetSpeed(CONFIG.CrawlSpeed)
	elseif isCrouching then
		safeSetSpeed(CONFIG.CrouchSpeed)
	elseif isSprinting then
		safeSetSpeed(CONFIG.SprintSpeed)
	else
		safeSetSpeed(CONFIG.NormalSpeed)
	end
end

local function isMovingBackwards()
	local vel = RootPart.Velocity
	if Vector3.new(vel.X, 0, vel.Z).Magnitude < 0.5 then return false end
	return vel.Unit:Dot(RootPart.CFrame.LookVector) < -0.2
end

local function isMovingForward()
	local vel = RootPart.Velocity
	if Vector3.new(vel.X, 0, vel.Z).Magnitude < 0.5 then return false end
	return vel.Unit:Dot(RootPart.CFrame.LookVector) > 0.2
end

local function isObstructed()
	local head = Character:FindFirstChild("Head")
	if not head then return false end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {Character}
	return workspace:Raycast(head.Position, Vector3.new(0, 2.5, 0), params) ~= nil
end

local function isObstructedForStand()
	local head = Character:FindFirstChild("Head")
	if not head then return false end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {Character}
	return workspace:Raycast(head.Position, Vector3.new(0, 3.5, 0), params) ~= nil
end

local function canSprintNow()
	local can = RootPart:GetAttribute("CanSprint")
	if can == nil then return true end
	return can == true
end

local function shouldForceStopSprint()
	return RootPart:GetAttribute("ForceStopSprint") == true
end

local function stopCrouchAnims()
	if CrouchIdle and CrouchIdle.IsPlaying then CrouchIdle:Stop(0.2) end
	if CrouchWalk and CrouchWalk.IsPlaying then CrouchWalk:Stop(0.2) end
	currentCrouchAnim = nil
end

local function updateCrouchAnims()
	if not isCrouching or isCrawling or isTransitioning then return end

	if notMoving then
		if currentCrouchAnim ~= "idle" then
			if CrouchWalk and CrouchWalk.IsPlaying then CrouchWalk:Stop(0.2) end
			if CrouchIdle and not CrouchIdle.IsPlaying then
				CrouchIdle:Play(0.2)
				CrouchIdle:AdjustSpeed(CONFIG.CrouchIdleAnimSpeed)
			end
			currentCrouchAnim = "idle"
		end
	else
		if currentCrouchAnim ~= "walk" then
			if CrouchIdle and CrouchIdle.IsPlaying then CrouchIdle:Stop(0.2) end
			if CrouchWalk and not CrouchWalk.IsPlaying then
				CrouchWalk:Play(0.2)
				CrouchWalk:AdjustSpeed(CONFIG.CrouchWalkAnimSpeed)
			end
			currentCrouchAnim = "walk"
		end
	end
end

local function stopCrawlAnims()
	if CrawlIdle and CrawlIdle.IsPlaying then CrawlIdle:Stop(0.2) end
	if CrawlWalk and CrawlWalk.IsPlaying then CrawlWalk:Stop(0.2) end
	currentCrawlAnim = nil
end

local function updateCrawlAnims()
	if not isCrawling or isTransitioning then return end

	if notMoving then
		if currentCrawlAnim ~= "idle" then
			if CrawlWalk and CrawlWalk.IsPlaying then CrawlWalk:Stop(0.2) end
			if CrawlIdle and not CrawlIdle.IsPlaying then
				CrawlIdle:Play(0.2)
				CrawlIdle:AdjustSpeed(CONFIG.CrawlIdleAnimSpeed)
			end
			currentCrawlAnim = "idle"
		end
	else
		if currentCrawlAnim ~= "walk" then
			if CrawlIdle and CrawlIdle.IsPlaying then CrawlIdle:Stop(0.2) end
			if CrawlWalk and not CrawlWalk.IsPlaying then
				CrawlWalk:Play(0.2)
				CrawlWalk:AdjustSpeed(CONFIG.CrawlWalkAnimSpeed)
			end
			currentCrawlAnim = "walk"
		end
	end
end

local function startSprint()
	if isCrouching or isCrawling or isTransitioning then return end
	if isSprinting then return end
	if not canSprintNow() then return end

	isSprinting = true
	RootPart:SetAttribute("IsSprinting", true)
	applySpeed()
	tweenFOV(CONFIG.SprintFOV, CONFIG.SprintFOVTime)
end

local function stopSprint()
	if not isSprinting then return end
	isSprinting = false
	RootPart:SetAttribute("IsSprinting", false)
	applySpeed()
	if not isCrouching and not isCrawling then
		tweenFOV(CONFIG.DefaultFOV, CONFIG.DefaultFOVTime)
	end
end

local function doCrawl()
	if not crawlDebounce then return end
	if isCrawling or isTransitioning then return end
	if not isCrouching then return end
	if not isOnGround then return end

	crawlDebounce   = false
	isCrawling      = true
	isTransitioning = true

	setIKFeetEnabled(false)
	setCrawlLock(true)

	RootPart:SetAttribute("IsCrawling", true)

	stopCrouchAnims()

	tweenFOV(CONFIG.CrawlFOV, CONFIG.CrawlFOVTime)
	tweenCamOffset(CONFIG.CrawlCamOffset, 0.35)
	setVignette(1 - CONFIG.VignetteCrawl, CONFIG.VignetteFadeInTime)

	applySpeed()

	if CrouchToCrawl then
		CrouchToCrawl:Play(0.1)
		CrouchToCrawl:AdjustSpeed(1)

		local conn
		conn = CrouchToCrawl.Stopped:Connect(function()
			conn:Disconnect()
			isTransitioning = false
			if isCrawling then
				applySpeed()
				updateCrawlAnims()
			end
		end)
	else
		isTransitioning = false
		applySpeed()
		updateCrawlAnims()
	end

	task.delay(CONFIG.CrawlCooldown, function()
		crawlDebounce = true
	end)
end

local function doStopCrawl()
	if not isCrawling or isTransitioning then return end

	isCrawling      = false
	isTransitioning = true

	RootPart:SetAttribute("IsCrawling", false)

	stopCrawlAnims()

	tweenFOV(CONFIG.CrouchFOV, CONFIG.CrouchFOVTime)
	tweenCamOffset(CONFIG.CrouchCamOffset, 0.35)
	setVignette(1 - CONFIG.VignetteVisible, CONFIG.VignetteFadeOutTime)

	applySpeed()

	if CrawlToCrouch then
		CrawlToCrouch:Play(0.1)
		CrawlToCrouch:AdjustSpeed(1)

		local conn
		conn = CrawlToCrouch.Stopped:Connect(function()
			conn:Disconnect()
			isTransitioning = false
			if isCrouching and not isCrawling then
				applySpeed()
				updateCrouchAnims()

				setIKFeetEnabled(true)
				setCrawlLock(false)
			end
		end)
	else
		isTransitioning = false
		applySpeed()
		updateCrouchAnims()
		setIKFeetEnabled(true)
		setCrawlLock(false)
	end
end

local function doCrouch()
	if not crouchDebounce then return end
	if isCrouching or isTransitioning then return end
	if not isOnGround then return end

	crouchDebounce = false
	isSprinting    = false
	isCrouching    = true

	RootPart:SetAttribute("IsCrouching", true)

	applySpeed()
	updateCrouchAnims()

	setVignette(1 - CONFIG.VignetteVisible, CONFIG.VignetteFadeInTime)
	tweenFOV(CONFIG.CrouchFOV, CONFIG.CrouchFOVTime)

	Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	tweenCamOffset(CONFIG.CrouchCamOffset, 0.25)

	task.delay(CONFIG.CrouchCooldown, function()
		crouchDebounce = true
	end)
end

local function doStandUp()
	if not isCrouching or isTransitioning then return end
	if isObstructed() then return end

	if isCrawling then
		if isObstructedForStand() then return end
		doStopCrawl()

		local transLen = (CrawlToCrouch and CrawlToCrouch.Length) or 0.3
		task.delay(transLen + 0.05, function()
			if not isCrawling and isCrouching and not isTransitioning then
				doStandUp()
			end
		end)
		return
	end

	isCrouching       = false
	currentCrouchAnim = nil

	RootPart:SetAttribute("IsCrouching", false)

	stopCrouchAnims()
	applySpeed()

	setVignette(1, CONFIG.VignetteFadeOutTime)
	tweenFOV(CONFIG.DefaultFOV, CONFIG.DefaultFOVTime)

	Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	tweenCamOffset(0, 0.25)
end

UIS.InputBegan:Connect(function(input, typing)
	if typing then return end

	if input.KeyCode == CONFIG.CrouchKey then
		if isCrawling then
			doStopCrawl()
		elseif isCrouching then
			doStandUp()
		else
			doCrouch()
		end
		return
	end

	if input.KeyCode == CONFIG.CrawlKey then
		if isCrawling then
			doStopCrawl()
		elseif isCrouching then
			doCrawl()
		end
		return
	end

	for _, key in ipairs(CONFIG.SprintKeys) do
		if input.KeyCode == key then
			sprintKeyHeld = true
			if not isCrouching and not isCrawling
				and not isTransitioning and isMovingForward() then
				startSprint()
			end
			return
		end
	end
end)

UIS.InputEnded:Connect(function(input, _typing)
	for _, key in ipairs(CONFIG.SprintKeys) do
		if input.KeyCode == key then
			sprintKeyHeld = false
			sprintExhaustedLock = false
			stopSprint()
			return
		end
	end
end)

RunService.Heartbeat:Connect(function(dt)
	notMoving  = Humanoid.MoveDirection.Magnitude < 0.1
	isOnGround = Humanoid.FloorMaterial ~= Enum.Material.Air

	local targetSpeed
	if isTransitioning then
		targetSpeed = SPEED_FLOOR
	elseif isCrawling then
		targetSpeed = CONFIG.CrawlSpeed
	elseif isCrouching then
		targetSpeed = CONFIG.CrouchSpeed
	elseif isSprinting then
		targetSpeed = CONFIG.SprintSpeed
	else
		targetSpeed = CONFIG.NormalSpeed
	end
	Humanoid.WalkSpeed = math.max(targetSpeed, SPEED_FLOOR)

	if (isCrawling or isTransitioning) then
		if not ikCurrentlyDisabled then
			setIKFeetEnabled(false)
		end
		if not RootPart:GetAttribute("CrawlLock") then
			setCrawlLock(true)
		end
	end

	if isCrouching or isCrawling then
		if not isOnGround then
			freefallTimer += dt
			if freefallTimer >= CONFIG.MaxFreefallTime then
				if isCrawling then
					isCrawling      = false
					isTransitioning = false
					RootPart:SetAttribute("IsCrawling", false)
					stopCrawlAnims()
					if CrouchToCrawl and CrouchToCrawl.IsPlaying then
						CrouchToCrawl:Stop(0)
					end
					if CrawlToCrouch and CrawlToCrouch.IsPlaying then
						CrawlToCrouch:Stop(0)
					end
				end
				if isCrouching then
					isCrouching       = false
					isTransitioning   = false
					currentCrouchAnim = nil
					RootPart:SetAttribute("IsCrouching", false)
					stopCrouchAnims()
					Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
					tweenCamOffset(0, 0.2)
					setVignette(1, CONFIG.VignetteFadeOutTime)
					tweenFOV(CONFIG.DefaultFOV, CONFIG.DefaultFOVTime)
				end

				setIKFeetEnabled(true)
				setCrawlLock(false)
			end
		else
			freefallTimer = 0
		end
	else
		freefallTimer = 0
	end

	if isCrawling then
		updateCrawlAnims()
	elseif isCrouching then
		updateCrouchAnims()
	end

	if not isCrouching and not isCrawling and not isTransitioning then
		if isSprinting and shouldForceStopSprint() then
			stopSprint()
			sprintExhaustedLock = true
		end

		if isSprinting then
			if isMovingBackwards() or notMoving then
				stopSprint()
			end
		else
			if sprintKeyHeld and isMovingForward() and canSprintNow() and not sprintExhaustedLock then
				startSprint()
			end
		end
	end
end)

Humanoid.StateChanged:Connect(function(_, newState)
	if newState == Enum.HumanoidStateType.Dead
		or newState == Enum.HumanoidStateType.Climbing
		or newState == Enum.HumanoidStateType.Swimming
		or newState == Enum.HumanoidStateType.Seated then

		if isCrawling then
			isCrawling      = false
			isTransitioning = false
			RootPart:SetAttribute("IsCrawling", false)
			stopCrawlAnims()
			if CrouchToCrawl and CrouchToCrawl.IsPlaying then CrouchToCrawl:Stop(0) end
			if CrawlToCrouch and CrawlToCrouch.IsPlaying then CrawlToCrouch:Stop(0) end
		end
		if isCrouching then
			isCrouching       = false
			isTransitioning   = false
			currentCrouchAnim = nil
			RootPart:SetAttribute("IsCrouching", false)
			stopCrouchAnims()
			Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
			tweenCamOffset(0, 0.25)
			setVignette(1, CONFIG.VignetteFadeOutTime)
			tweenFOV(CONFIG.DefaultFOV, CONFIG.DefaultFOVTime)
		end

		setIKFeetEnabled(true)
		setCrawlLock(false)
	end
end)

plr.CharacterAdded:Connect(function(newChar)
	Character = newChar
	Humanoid  = newChar:WaitForChild("Humanoid")
	RootPart  = newChar:WaitForChild("HumanoidRootPart")

	Animator = Humanoid:FindFirstChildOfClass("Animator")
		or Instance.new("Animator", Humanoid)

	CrouchIdle    = safeLoadAnim("Crouching")
	CrouchWalk    = safeLoadAnim("CrouchWalk")
	CrouchToCrawl = safeLoadAnim("CrouchToCrawl")
	CrawlIdle     = safeLoadAnim("CrawlIdle")
	CrawlWalk     = safeLoadAnim("CrawlWalk")
	CrawlToCrouch = safeLoadAnim("CrawlToCrouch")

	if CrawlIdle then CrawlIdle.Looped = true end
	if CrawlWalk then CrawlWalk.Looped = true end
	if CrouchToCrawl then CrouchToCrawl.Looped = false end
	if CrawlToCrouch then CrawlToCrouch.Looped = false end

	isCrouching       = false
	isCrawling        = false
	isTransitioning   = false
	isSprinting       = false
	sprintKeyHeld     = false
	sprintExhaustedLock = false
	crouchDebounce    = true
	crawlDebounce     = true
	currentCrouchAnim = nil
	currentCrawlAnim  = nil
	freefallTimer     = 0
	ikCurrentlyDisabled = false

	RootPart:SetAttribute("IsCrouching",     false)
	RootPart:SetAttribute("IsSprinting",     false)
	RootPart:SetAttribute("IsCrawling",      false)
	RootPart:SetAttribute("CrawlLock",       false)
	RootPart:SetAttribute("CanSprint",       true)
	RootPart:SetAttribute("ForceStopSprint", false)

	Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)

	if VignetteElement then
		if VignetteElement:IsA("ImageLabel") then
			VignetteElement.ImageTransparency = 1
		else
			VignetteElement.BackgroundTransparency = 1
		end
	end

	Humanoid.StateChanged:Connect(function(_, newState)
		if newState == Enum.HumanoidStateType.Dead then
			if isCrawling then
				isCrawling      = false
				isTransitioning = false
				RootPart:SetAttribute("IsCrawling", false)
				stopCrawlAnims()
			end
			if isCrouching then
				isCrouching     = false
				isTransitioning = false
				RootPart:SetAttribute("IsCrouching", false)
				stopCrouchAnims()
				Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
			end
			setIKFeetEnabled(true)
			setCrawlLock(false)
		end
	end)
end)

RootPart:SetAttribute("IsCrouching",     false)
RootPart:SetAttribute("IsSprinting",     false)
RootPart:SetAttribute("IsCrawling",      false)
RootPart:SetAttribute("CrawlLock",       false)
RootPart:SetAttribute("CanSprint",       true)
RootPart:SetAttribute("ForceStopSprint", false)]],
	[29] = [[
local Figure = script.Parent
local Torso = Figure:WaitForChild("Torso")
local Humanoid = Figure:WaitForChild("Humanoid")
local HumanoidRootPart = Figure:WaitForChild("HumanoidRootPart")
local FOOT_OFFSET = Vector3.new(0, -2.9, 0)

local sprintImpactTemplate = script:FindFirstChild("SprintImpact")
local sprintEmitter

if sprintImpactTemplate then
	local impactAttachment = sprintImpactTemplate:Clone()
	impactAttachment.Position = FOOT_OFFSET
	impactAttachment.Orientation = Vector3.new(-90, 0, 0)
	impactAttachment.Parent = HumanoidRootPart

	sprintEmitter = impactAttachment:FindFirstChildWhichIsA("ParticleEmitter")
	sprintEmitter2 = impactAttachment:FindFirstChildWhichIsA("ParticleEmitter2")
	sprintEmitter3 = impactAttachment:FindFirstChildWhichIsA("ParticleEmitter3")
	sprintEmitter4 = impactAttachment:FindFirstChildWhichIsA("ParticleEmitter4")

	if not sprintEmitter then
		__r6m_noop()
	end
else
	__r6m_noop()
end

local sprintDustPlayed = false
local pose = "Standing"

local ContentProvider = game:GetService("ContentProvider")

local currentAnim = ""
local currentAnimInstance = nil
local currentAnimTrack = nil
local currentAnimKeyframeHandler = nil
local currentAnimSpeed = 1.0
local isAirborne = false

local TRANSITIONS = {
	idle_to_walk = 0.25,
	walk_to_idle = 0.30,
	walk_to_run  = 0.18,
	run_to_walk  = 0.22,
	run_to_idle  = 0.30,
	default      = 0.28,
}

local animTable = {}

local animNames = {
	idle = {
		{ id = "http://www.roblox.com/asset/?id=77181920794051", weight = 9 },
		{ id = "http://www.roblox.com/asset/?id=77181920794051", weight = 1 },
	},
	walk = {
		{ id = "http://www.roblox.com/asset/?id=125038208630708", weight = 10 },
	},
	run = {
		{ id = "http://www.roblox.com/asset/?id=96383664079896", weight = 10 },
	},
	climb = {
		{ id = "http://www.roblox.com/asset/?id=132969691712833", weight = 10 },
	},
	sit = {
		{ id = "http://www.roblox.com/asset/?id=178130996", weight = 10 },
	},
	fall = {
		{ id = "http://www.roblox.com/asset/?id=71277689201143", weight = 10 },
	},

	jump = {
		{ id = "http://www.roblox.com/asset/?id=123602498784037", weight = 10 },
	},
}

local function configureAnimationSet(name, fileList)
	animTable[name] = { count = 0, totalWeight = 0 }

	for i, anim in ipairs(fileList) do
		local inst = Instance.new("Animation")
		inst.Name = name
		inst.AnimationId = anim.id
		animTable[name][i] = { anim = inst, weight = anim.weight }
		animTable[name].count += 1
		animTable[name].totalWeight += anim.weight
	end
end

for name, list in pairs(animNames) do
	configureAnimationSet(name, list)
end

pcall(function()
	local assets = {}
	for _, set in pairs(animTable) do
		for i = 1, set.count do
			table.insert(assets, set[i].anim)
		end
	end
	ContentProvider:PreloadAsync(assets)
end)

local function pickAnim(name)
	local set = animTable[name]
	if not set or set.count == 0 then return nil end
	local roll = math.random(1, set.totalWeight)
	local idx = 1
	while roll > set[idx].weight do
		roll -= set[idx].weight
		idx  += 1
	end
	return set[idx].anim
end

local function getTransition(from, to)
	return TRANSITIONS[from .. "_to_" .. to] or TRANSITIONS.default
end

local function stopAllAnimations()
	local old = currentAnim
	currentAnim = ""
	currentAnimInstance = nil
	if currentAnimKeyframeHandler then
		currentAnimKeyframeHandler:Disconnect()
		currentAnimKeyframeHandler = nil
	end
	if currentAnimTrack then
		currentAnimTrack:Stop(TRANSITIONS.default)
		currentAnimTrack:Destroy()
		currentAnimTrack = nil
	end
	return old
end

local function setAnimationSpeed(speed)
	if speed == currentAnimSpeed then return end
	currentAnimSpeed = speed
	if currentAnimTrack then
		currentAnimTrack:AdjustSpeed(speed)
	end
end

local function playAnimation(animName, forcedTransition)
	local hrp = Figure:FindFirstChild("HumanoidRootPart")

	if hrp and hrp:GetAttribute("IsLanding") then
		return
	end

	if hrp and hrp:GetAttribute("IsCrouching") then
		if animName ~= "sit" and animName ~= "climb" then
			return
		end
	end

	local anim = pickAnim(animName)
	if not anim then return end
	if anim == currentAnimInstance then return end

	local transition = forcedTransition or getTransition(currentAnim, animName)

	if currentAnimTrack then
		currentAnimTrack:Stop(transition)
		currentAnimTrack:Destroy()
	end
	if currentAnimKeyframeHandler then
		currentAnimKeyframeHandler:Disconnect()
	end

	currentAnimSpeed    = 1.0
	currentAnimTrack    = __R6LoadAnimation(Humanoid, anim)
	currentAnimTrack.Priority = Enum.AnimationPriority.Core
	currentAnimTrack:Play(transition)
	currentAnim         = animName
	currentAnimInstance = anim

	currentAnimKeyframeHandler = currentAnimTrack.KeyframeReached:Connect(
		function(frame)
			if frame == "End" then
				local rName  = currentAnim
				local rSpeed = currentAnimSpeed
				playAnimation(rName)
				setAnimationSpeed(rSpeed)
			end
		end
	)
end

local function isMovingBackwards()
	local hrp = Figure:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	local v = hrp.Velocity
	if v.Magnitude < 0.5 then return false end
	return v.Unit:Dot(hrp.CFrame.LookVector) < -0.2
end

local SPRINT_SPEED_THRESHOLD = 20

function onRunning(speed)
	local hrp = Figure:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:GetAttribute("IsCrouching") then return end
	if hrp and hrp:GetAttribute("IsLanding") then return end
	if isAirborne then return end

	if speed > 0.5 then
		if isMovingBackwards() then
			playAnimation("walk")
			setAnimationSpeed(-speed / 14.5)
		elseif Humanoid.WalkSpeed >= SPRINT_SPEED_THRESHOLD then
			playAnimation("run")
			setAnimationSpeed(1.3)

			if not sprintDustPlayed then
				sprintDustPlayed = true
				if sprintEmitter then
					sprintEmitter:Emit(20)
				end
				if sprintEmitter2 then
					sprintEmitter2:Emit(20)
				end
				if sprintEmitter3 then
					sprintEmitter3:Emit(20)
				end
				if sprintEmitter4 then
					sprintEmitter4:Emit(20)
				end
			end
		else
			playAnimation("walk")
			setAnimationSpeed(speed / 14.5)
		end
		pose = "Running"
	else
		playAnimation("idle")
		pose = "Standing"
	end
	if Humanoid.WalkSpeed < SPRINT_SPEED_THRESHOLD then
		sprintDustPlayed = false
	end
end

function onDied()             pose = "Dead"               end
function onGettingUp()        pose = "GettingUp"          end
function onFallingDown()      pose = "FallingDown"        end
function onSeated()           pose = "Seated"             end
function onPlatformStanding() pose = "PlatformStanding"   end

function onSwimming(speed)
	pose = speed > 0 and "Running" or "Standing"
end

function onClimbing(speed)
	playAnimation("climb", 0.1)
	setAnimationSpeed(speed / 12.0)
	pose = "Climbing"
end

function onFreeFall()
	isAirborne = true
	playAnimation("fall", 0.3)
	pose = "FreeFall"
end

function onJumping(active)
	local hrp = Figure:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:GetAttribute("IsCrouching") then return end

	if active then
		isAirborne = true
		playAnimation("jump", 0.1)
		pose = "Jumping"
	end
end

local lastTick = 0
function move(time)
	local dt = time - lastTick
	lastTick = time

	if pose == "Seated" then
		playAnimation("sit", 0.5)
	elseif pose == "Dead"
		or pose == "GettingUp"
		or pose == "FallingDown"
		or pose == "PlatformStanding" then
		stopAllAnimations()
	end
end

Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
Humanoid:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)

Humanoid.Died:Connect(onDied)
Humanoid.Running:Connect(onRunning)
Humanoid.Climbing:Connect(onClimbing)
Humanoid.GettingUp:Connect(onGettingUp)
Humanoid.FreeFalling:Connect(onFreeFall)
Humanoid.FallingDown:Connect(onFallingDown)
Humanoid.Seated:Connect(onSeated)
Humanoid.PlatformStanding:Connect(onPlatformStanding)
Humanoid.Swimming:Connect(onSwimming)
Humanoid.Jumping:Connect(onJumping)

Humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
	if Humanoid.WalkSpeed >= SPRINT_SPEED_THRESHOLD then
		if not sprintDustPlayed then
			sprintDustPlayed = true

			if sprintEmitter then
				sprintEmitter:Emit(60)
			end
			if sprintEmitter2 then
				sprintEmitter2:Emit(60)
			end
			if sprintEmitter3 then
				sprintEmitter3:Emit(60)
			end
			if sprintEmitter4 then
				sprintEmitter4:Emit(60)
			end
		end
	else
		sprintDustPlayed = false
	end
end)

Humanoid.StateChanged:Connect(function(_, newState)
	if newState == Enum.HumanoidStateType.Landed
		or newState == Enum.HumanoidStateType.Running
		or newState == Enum.HumanoidStateType.RunningNoPhysics then
		isAirborne = false

		task.defer(function()
			local hrp = Figure:FindFirstChild("HumanoidRootPart")
			local horizSpeed = 0
			if hrp then
				local v = hrp.Velocity
				horizSpeed = Vector3.new(v.X, 0, v.Z).Magnitude
			end
			onRunning(horizSpeed)
		end)
	end
end)

HumanoidRootPart:GetAttributeChangedSignal("IsLanding"):Connect(function()
	if HumanoidRootPart:GetAttribute("IsLanding") then
		stopAllAnimations()
		return
	end
	task.defer(function()
		local v = HumanoidRootPart.Velocity
		local horizSpeed = Vector3.new(v.X, 0, v.Z).Magnitude
		onRunning(horizSpeed)
	end)
end)

playAnimation("idle", 0.3)
pose = "Standing"

while Figure.Parent ~= nil do
	local __waitTime = task.wait(0.1)
	move(__waitTime)
end]],
}

local NODES = {
	{i=1, c="Folder", n="ReplicatedStorage", ch={
		{i=6, c="Part", n="RayPart", p={Anchored=false, BottomSurface=Enum.SurfaceType.Smooth, CFrame=CFrame.new(-19.43496, 1.10001, 15.62622, 1, 0, 0, 0, 1, 0, 0, 0, 1), CanCollide=false, CastShadow=true, Color=Color3.new(0.63922, 0.63529, 0.64706), Massless=false, Material=Enum.Material.Plastic, Reflectance=0, Shape=Enum.PartType.Block, Size=Vector3.new(0.2, 0.2, 0.2), TopSurface=Enum.SurfaceType.Smooth, Transparency=1}},
		{i=7, c="Model", n="ViewModel", r={PrimaryPart=13}, ch={
			{i=8, c="Humanoid", n="Humanoid", p={HipHeight=0, RigType=Enum.HumanoidRigType.R6}},
			{i=9, c="Pants", n="Pants"},
			{i=10, c="Part", n="Left Leg", p={Anchored=true, BottomSurface=Enum.SurfaceType.Smooth, CFrame=CFrame.new(-14.06, 0.6, 1.98, 1, 0, 0, 0, 1, 0, 0, 0, 1), CanCollide=false, CastShadow=true, Color=Color3.new(0.63922, 0.63529, 0.64706), Massless=false, Material=Enum.Material.Plastic, Reflectance=0, Shape=Enum.PartType.Block, Size=Vector3.new(1, 2, 1), TopSurface=Enum.SurfaceType.Studs, Transparency=0}, ch={
				{i=11, c="Snap", n="Snap", p={C0=CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), C1=CFrame.new(-0.5, -1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)}, r={Part0=10}},
				{i=12, c="Attachment", n="LeftFootAttachment", p={CFrame=CFrame.new(0, -1, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)}}
			}},
			{i=13, c="Part", n="HumanoidRootPart", p={Anchored=true, BottomSurface=Enum.SurfaceType.Smooth, CFrame=CFrame.new(-13.56, 2.6, 1.98, 1, 0, 0, 0, 1, 0, 0, 0, 1), CanCollide=false, CastShadow=true, Color=Color3.new(0.63922, 0.63529, 0.64706), Massless=false, Material=Enum.Material.Plastic, Reflectance=0, Shape=Enum.PartType.Block, Size=Vector3.new(2, 2, 1), TopSurface=Enum.SurfaceType.Smooth, Transparency=1}, ch={
				{i=14, c="Motor6D", n="Right Leg", p={C0=CFrame.new(0.5, -2, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1), C1=CFrame.new(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)}, r={Part0=13, Part1=16}},
				{i=15, c="Motor6D", n="Left Leg", p={C0=CFrame.new(-0.5, -2, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1), C1=CFrame.new(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)}, r={Part0=13, Part1=10}}
			}},
			{i=16, c="Part", n="Right Leg", p={Anchored=true, BottomSurface=Enum.SurfaceType.Smooth, CFrame=CFrame.new(-13.06, 0.6, 1.98, 1, 0, 0, 0, 1, 0, 0, 0, 1), CanCollide=false, CastShadow=true, Color=Color3.new(0.63922, 0.63529, 0.64706), Massless=false, Material=Enum.Material.Plastic, Reflectance=0, Shape=Enum.PartType.Block, Size=Vector3.new(1, 2, 1), TopSurface=Enum.SurfaceType.Studs, Transparency=0}, ch={
				{i=17, c="Snap", n="Snap", p={C0=CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), C1=CFrame.new(0.5, -1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)}, r={Part0=16}},
				{i=18, c="Attachment", n="RightFootAttachment", p={CFrame=CFrame.new(0, -1, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)}}
			}}
		}},
		{i=19, c="ModuleScript", n="CameraShaker", s=1, ch={
			{i=20, c="ModuleScript", n="CameraShakeInstance", s=2},
			{i=21, c="ModuleScript", n="CameraShakePresets", s=3}
		}},
		{i=22, c="ModuleScript", n="CameraShakeCall", s=4},
		{i=23, c="Folder", n="Modules", ch={
			{i=24, c="ModuleScript", n="FootstepModule", s=5, ch={
				{i=25, c="Folder", n="Footsteps", ch={
					{i=26, c="ModuleScript", n="Default", s=6},
					{i=27, c="ModuleScript", n="Fart", s=7},
					{i=28, c="ModuleScript", n="Water", s=8}
				}},
				{i=29, c="Folder", n="Landing", ch={
					{i=30, c="ModuleScript", n="Default", s=9},
					{i=31, c="ModuleScript", n="Fart", s=10},
					{i=32, c="ModuleScript", n="Water", s=11}
				}},
				{i=33, c="Folder", n="Jumping", ch={
					{i=34, c="ModuleScript", n="Default", s=12},
					{i=35, c="ModuleScript", n="Fart", s=13},
					{i=36, c="ModuleScript", n="Water", s=14}
				}}
			}}
		}},
		{i=37, c="Folder", n="FallSystem", ch={
			{i=38, c="Part", n="Dust", p={Anchored=true, BottomSurface=Enum.SurfaceType.Smooth, CFrame=CFrame.new(74.32501, 5.5, -79.96002, 1, 0, 0, 0, 1, 0, 0, 0, 1), CanCollide=false, CastShadow=false, Color=Color3.new(0.63922, 0.63529, 0.64706), Massless=false, Material=Enum.Material.Plastic, Reflectance=0, Shape=Enum.PartType.Block, Size=Vector3.new(1, 1, 1), TopSurface=Enum.SurfaceType.Smooth, Transparency=1}, ch={
				{i=39, c="Attachment", n="Attachment", p={CFrame=CFrame.new(-0.00002, -2.49989, -1.93997, 1, 0, 0, 0, 1, 0, 0, 0, 1)}, ch={
					{i=40, c="ParticleEmitter", n="Dust", p={Acceleration=Vector3.new(0, 1, 0), Brightness=1, Color=ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1))}), Drag=5, EmissionDirection=Enum.NormalId.Back, Enabled=false, FlipbookFramerate=NumberRange.new(1, 1), FlipbookLayout=Enum.ParticleFlipbookLayout.None, FlipbookMode=Enum.ParticleFlipbookMode.Loop, FlipbookStartRandom=false, Lifetime=NumberRange.new(0.3, 0.5), LightEmission=0.1, LightInfluence=1, LockedToPart=false, Orientation=Enum.ParticleOrientation.FacingCamera, Rate=60, RotSpeed=NumberRange.new(40, 40), Rotation=NumberRange.new(0, 360), Shape=Enum.ParticleEmitterShape.Box, ShapeInOut=Enum.ParticleEmitterShapeInOut.Outward, ShapePartial=1, ShapeStyle=Enum.ParticleEmitterShapeStyle.Volume, Size=NumberSequence.new({NumberSequenceKeypoint.new(0, 1.8457, 0), NumberSequenceKeypoint.new(0.38005, 2.2722, 0.375), NumberSequenceKeypoint.new(0.73805, 2.72716, 1.0625), NumberSequenceKeypoint.new(1, 3.55591, 0.6875)}), Speed=NumberRange.new(10, 15), SpreadAngle=Vector2.new(0, 40), Squash=NumberSequence.new({NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0)}), TimeScale=1, Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0, 0.75, 0), NumberSequenceKeypoint.new(1, 1, 0)}), VelocityInheritance=0, WindAffectsDrag=false, ZOffset=0, Texture="rbxassetid://122434532"}, a={EmitCount=10}}
				}}
			}}
		}}
	}},
	{i=2, c="Folder", n="SoundService", ch={
		{i=41, c="SoundGroup", n="Main", p={Volume=1}, ch={
			{i=42, c="SoundGroup", n="Character", p={Volume=1}, ch={
				{i=43, c="SoundGroup", n="Landing", p={Volume=1}},
				{i=44, c="SoundGroup", n="Jumping", p={Volume=1}},
				{i=45, c="SoundGroup", n="Footsteps", p={Volume=1}}
			}}
		}},
		{i=46, c="Folder", n="FallSounds", ch={
			{i=47, c="Sound", n="LargeFall", p={Looped=false, PlayOnRemove=false, PlaybackSpeed=1, RollOffMaxDistance=10000, RollOffMinDistance=10, RollOffMode=Enum.RollOffMode.Inverse, TimePosition=0, Volume=0.3, SoundId="rbxassetid://87304538225333"}},
			{i=48, c="Sound", n="MediumFall", p={Looped=false, PlayOnRemove=false, PlaybackSpeed=1, RollOffMaxDistance=10000, RollOffMinDistance=10, RollOffMode=Enum.RollOffMode.Inverse, TimePosition=0, Volume=0.3, SoundId="rbxassetid://139985956189349"}},
			{i=49, c="Sound", n="SmallFall", p={Looped=false, PlayOnRemove=false, PlaybackSpeed=1, RollOffMaxDistance=10000, RollOffMinDistance=10, RollOffMode=Enum.RollOffMode.Inverse, TimePosition=0, Volume=0.3, SoundId="rbxassetid://124829818510825"}}
		}}
	}},
	{i=3, c="Folder", n="Gui", ch={
		{i=50, c="ScreenGui", n="R6M_Vignette", p={DisplayOrder=0, Enabled=true, ResetOnSpawn=false, ZIndexBehavior=Enum.ZIndexBehavior.Global}, ch={
			{i=51, c="ImageLabel", n="Vignette", p={AnchorPoint=Vector2.new(0, 0), BackgroundColor3=Color3.new(1, 1, 1), BackgroundTransparency=1, BorderSizePixel=1, ImageColor3=Color3.new(0.05882, 0.01961, 0), ImageTransparency=0.666, Position=UDim2.new(0, 0, 0, 0), ScaleType=Enum.ScaleType.Stretch, Size=UDim2.new(1, 0, 1, 0), Visible=true, ZIndex=10, Image="http://www.roblox.com/asset/?id=5340755835"}}
		}},
		{i=52, c="ScreenGui", n="R6M_FrostVignette", p={Enabled=true, ResetOnSpawn=false, IgnoreGuiInset=true, DisplayOrder=0, ZIndexBehavior=Enum.ZIndexBehavior.Sibling}, ch={
			{i=53, c="ImageLabel", n="Vignette", p={Size=UDim2.new(1, 0, 1, 0), Position=UDim2.new(0, 0, 0, 0), AnchorPoint=Vector2.new(0, 0), BackgroundTransparency=1, BorderSizePixel=0, Image="rbxassetid://10344339712", ImageColor3=Color3.new(1, 1, 1), ImageTransparency=1, ScaleType=Enum.ScaleType.Stretch, ZIndex=1, Visible=true}}
		}}
	}},
	{i=4, c="Folder", n="PersistentScripts", ch={
		{i=54, c="LocalScript", n="Ui", s=15},
		{i=55, c="LocalScript", n="Bobbing Camera", s=16},
		{i=56, c="LocalScript", n="StaminaSystem", s=17, ch={
			{i=57, c="Sound", n="HeartBeatSound", p={Looped=false, PlayOnRemove=false, PlaybackSpeed=1, RollOffMaxDistance=10000, RollOffMinDistance=10, RollOffMode=Enum.RollOffMode.Inverse, TimePosition=0, Volume=0.5, SoundId="rbxassetid://72495845036245"}}
		}},
		{i=58, c="LocalScript", n="IK", s=18},
		{i=59, c="LocalScript", n="Footsteps", s=19},
		{i=60, c="LocalScript", n="DeathScreenUI", s=20, ch={
			{i=61, c="Sound", n="DeathSound", p={Looped=false, PlayOnRemove=false, PlaybackSpeed=1, RollOffMaxDistance=10000, RollOffMinDistance=10, RollOffMode=Enum.RollOffMode.Inverse, TimePosition=0, Volume=0.5, SoundId="rbxassetid://140695149439373"}}
		}},
		{i=62, c="LocalScript", n="DamageScreen", s=21}
	}},
	{i=5, c="Folder", n="CharacterScripts", ch={
		{i=63, c="LocalScript", n="R6M_Turning", s=22},
		{i=64, c="LocalScript", n="R6M_FallSystem", s=23, ch={
			{i=65, c="Attachment", n="LandingImpact", p={CFrame=CFrame.new(0, -3, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)}, ch={
				{i=66, c="ParticleEmitter", n="LandingDust", p={Acceleration=Vector3.new(0, 0, 0), Brightness=0, Color=ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.new(0.16863, 0.16863, 0.16863)), ColorSequenceKeypoint.new(1, Color3.new(0.16863, 0.16863, 0.16863))}), Drag=0, EmissionDirection=Enum.NormalId.Front, Enabled=false, FlipbookFramerate=NumberRange.new(1, 1), FlipbookLayout=Enum.ParticleFlipbookLayout.None, FlipbookMode=Enum.ParticleFlipbookMode.Loop, FlipbookStartRandom=false, Lifetime=NumberRange.new(0.4, 0.4), LightEmission=1, LightInfluence=0.15, LockedToPart=false, Orientation=Enum.ParticleOrientation.VelocityPerpendicular, Rate=5, RotSpeed=NumberRange.new(0, 0), Rotation=NumberRange.new(-360, 360), Shape=Enum.ParticleEmitterShape.Box, ShapeInOut=Enum.ParticleEmitterShapeInOut.Outward, ShapePartial=1, ShapeStyle=Enum.ParticleEmitterShapeStyle.Volume, Size=NumberSequence.new({NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(0.05449, 2.29058, 0.2049), NumberSequenceKeypoint.new(0.1891, 4.03578, 0.49084), NumberSequenceKeypoint.new(0.39808, 5.34469, 0.65103), NumberSequenceKeypoint.new(0.63269, 6.27183, 0.80175), NumberSequenceKeypoint.new(1, 7.52619, 1.19983)}), Speed=NumberRange.new(0.01199, 0.01199), SpreadAngle=Vector2.new(5, 5), Squash=NumberSequence.new({NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0)}), TimeScale=1, Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(0.06955, 0.40625, 0), NumberSequenceKeypoint.new(0.36196, 0.74375, 0), NumberSequenceKeypoint.new(1, 1, 0)}), VelocityInheritance=0, WindAffectsDrag=false, ZOffset=0, Texture="rbxassetid://9660494013"}, a={EmitCount=1}}
			}}
		}},
		{i=67, c="LocalScript", n="R6M_CustomShiftLock", s=24, ch={
			{i=68, c="ModuleScript", n="SmoothShiftLock", s=25, ch={
				{i=69, c="ModuleScript", n="Maid", s=26},
				{i=70, c="ModuleScript", n="Spring", s=27}
			}}
		}},
		{i=71, c="LocalScript", n="R6M_Crouching", s=28, ch={
			{i=72, c="Sound", n="GetUp", p={Looped=false, PlayOnRemove=false, PlaybackSpeed=1, RollOffMaxDistance=1, RollOffMinDistance=0, RollOffMode=Enum.RollOffMode.Inverse, TimePosition=0, Volume=1.5, SoundId="rbxassetid://9113468907"}},
			{i=73, c="Sound", n="Crouch", p={Looped=false, PlayOnRemove=false, PlaybackSpeed=1, RollOffMaxDistance=1, RollOffMinDistance=0, RollOffMode=Enum.RollOffMode.Inverse, TimePosition=0, Volume=1, SoundId="rbxassetid://3746956704"}},
			{i=74, c="Animation", n="Crouching", p={AnimationId="rbxassetid://99310824682831"}},
			{i=75, c="Animation", n="CrouchWalk", p={AnimationId="rbxassetid://75389389155590"}},
			{i=76, c="Animation", n="CrouchToCrawl", p={AnimationId="rbxassetid://112601350268211"}},
			{i=77, c="Animation", n="CrawlIdle", p={AnimationId="rbxassetid://73311533107544"}},
			{i=78, c="Animation", n="CrawlWalk", p={AnimationId="rbxassetid://95112663243010"}},
			{i=79, c="Animation", n="CrawlToCrouch", p={AnimationId="rbxassetid://83587230625164"}}
		}},
		{i=80, c="LocalScript", n="R6M_Animate", s=29, ch={
			{i=81, c="NumberValue", n="ScaleDampeningPercent", p={Value=0.4}},
			{i=82, c="Attachment", n="SprintImpact", p={CFrame=CFrame.new(0, -3, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)}, ch={
				{i=83, c="ParticleEmitter", n="ParticleEmitter3", p={Acceleration=Vector3.new(0, 0, 0), Brightness=1, Color=ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.new(0.38824, 0.38824, 0.38824)), ColorSequenceKeypoint.new(1, Color3.new(0.38824, 0.38824, 0.38824))}), Drag=9, EmissionDirection=Enum.NormalId.Front, Enabled=false, FlipbookFramerate=NumberRange.new(1, 1), FlipbookLayout=Enum.ParticleFlipbookLayout.None, FlipbookMode=Enum.ParticleFlipbookMode.Loop, FlipbookStartRandom=false, Lifetime=NumberRange.new(0.4, 1.2), LightEmission=0.25, LightInfluence=0.75, LockedToPart=false, Orientation=Enum.ParticleOrientation.FacingCamera, Rate=120, RotSpeed=NumberRange.new(0, 0), Rotation=NumberRange.new(-360, 360), Shape=Enum.ParticleEmitterShape.Box, ShapeInOut=Enum.ParticleEmitterShapeInOut.Outward, ShapePartial=1, ShapeStyle=Enum.ParticleEmitterShapeStyle.Volume, Size=NumberSequence.new({NumberSequenceKeypoint.new(0, 1.32122, 0), NumberSequenceKeypoint.new(1, 1.32122, 0)}), Speed=NumberRange.new(3.77493, 28.31194), SpreadAngle=Vector2.new(0, 360), Squash=NumberSequence.new({NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0)}), TimeScale=1, Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0, 0.90164, 0), NumberSequenceKeypoint.new(1, 1, 0)}), VelocityInheritance=0, WindAffectsDrag=false, ZOffset=0.18875, Texture="rbxassetid://9544354287"}, a={EmitCount=18, EmitDelay=0}},
				{i=84, c="ParticleEmitter", n="ParticleEmitter4", p={Acceleration=Vector3.new(0, 0, 0), Brightness=1, Color=ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.new(0.58824, 0.56471, 0.58431)), ColorSequenceKeypoint.new(1, Color3.new(0.58824, 0.56471, 0.58431))}), Drag=6, EmissionDirection=Enum.NormalId.Back, Enabled=false, FlipbookFramerate=NumberRange.new(1, 1), FlipbookLayout=Enum.ParticleFlipbookLayout.None, FlipbookMode=Enum.ParticleFlipbookMode.Loop, FlipbookStartRandom=false, Lifetime=NumberRange.new(0.45, 1.4), LightEmission=1, LightInfluence=0, LockedToPart=false, Orientation=Enum.ParticleOrientation.VelocityParallel, Rate=20, RotSpeed=NumberRange.new(0, 0), Rotation=NumberRange.new(-90, -90), Shape=Enum.ParticleEmitterShape.Box, ShapeInOut=Enum.ParticleEmitterShapeInOut.Outward, ShapePartial=1, ShapeStyle=Enum.ParticleEmitterShapeStyle.Volume, Size=NumberSequence.new({NumberSequenceKeypoint.new(0, 0.85415, 0), NumberSequenceKeypoint.new(1, 0.85415, 0)}), Speed=NumberRange.new(5.1249, 43.56161), SpreadAngle=Vector2.new(0, 30), Squash=NumberSequence.new({NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 3, 0)}), TimeScale=1, Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0, 0.76536, 0), NumberSequenceKeypoint.new(0.46012, 0.9162, 0), NumberSequenceKeypoint.new(1, 1, 0)}), VelocityInheritance=0, WindAffectsDrag=false, ZOffset=0.42707, Texture="rbxassetid://9544366974"}, a={EmitCount=7, EmitDelay=0}},
				{i=85, c="ParticleEmitter", n="ParticleEmitter2", p={Acceleration=Vector3.new(0, -6.40612, 0), Brightness=1, Color=ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.new(0.58824, 0.56471, 0.58431)), ColorSequenceKeypoint.new(1, Color3.new(0.58824, 0.56471, 0.58431))}), Drag=6, EmissionDirection=Enum.NormalId.Back, Enabled=false, FlipbookFramerate=NumberRange.new(1, 1), FlipbookLayout=Enum.ParticleFlipbookLayout.None, FlipbookMode=Enum.ParticleFlipbookMode.Loop, FlipbookStartRandom=false, Lifetime=NumberRange.new(0.45, 1.4), LightEmission=1, LightInfluence=0, LockedToPart=false, Orientation=Enum.ParticleOrientation.FacingCamera, Rate=20, RotSpeed=NumberRange.new(-120, 120), Rotation=NumberRange.new(-360, 360), Shape=Enum.ParticleEmitterShape.Box, ShapeInOut=Enum.ParticleEmitterShapeInOut.Outward, ShapePartial=1, ShapeStyle=Enum.ParticleEmitterShapeStyle.Volume, Size=NumberSequence.new({NumberSequenceKeypoint.new(0, 1.7083, 0), NumberSequenceKeypoint.new(1, 1.7083, 0)}), Speed=NumberRange.new(3.4166, 29.89522), SpreadAngle=Vector2.new(25, 30), Squash=NumberSequence.new({NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0)}), TimeScale=1, Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0, 0.47486, 0), NumberSequenceKeypoint.new(0.25307, 0.75978, 0), NumberSequenceKeypoint.new(0.67331, 0.93296, 0), NumberSequenceKeypoint.new(1, 1, 0)}), VelocityInheritance=0, WindAffectsDrag=false, ZOffset=0.42707, Texture="rbxassetid://7216854921"}, a={EmitCount=12, EmitDelay=0}},
				{i=86, c="ParticleEmitter", n="ParticleEmitter", p={Acceleration=Vector3.new(0, 0, 0), Brightness=2, Color=ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.new(0.58824, 0.56471, 0.58431)), ColorSequenceKeypoint.new(1, Color3.new(0.58824, 0.56471, 0.58431))}), Drag=6, EmissionDirection=Enum.NormalId.Back, Enabled=false, FlipbookFramerate=NumberRange.new(1, 1), FlipbookLayout=Enum.ParticleFlipbookLayout.None, FlipbookMode=Enum.ParticleFlipbookMode.Loop, FlipbookStartRandom=false, Lifetime=NumberRange.new(0.45, 1.4), LightEmission=0, LightInfluence=0, LockedToPart=false, Orientation=Enum.ParticleOrientation.FacingCamera, Rate=20, RotSpeed=NumberRange.new(-120, 120), Rotation=NumberRange.new(-360, 360), Shape=Enum.ParticleEmitterShape.Box, ShapeInOut=Enum.ParticleEmitterShapeInOut.Outward, ShapePartial=1, ShapeStyle=Enum.ParticleEmitterShapeStyle.Volume, Size=NumberSequence.new({NumberSequenceKeypoint.new(0, 1.7083, 0), NumberSequenceKeypoint.new(1, 1.7083, 0)}), Speed=NumberRange.new(3.4166, 29.89522), SpreadAngle=Vector2.new(10, 30), Squash=NumberSequence.new({NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0)}), TimeScale=1, Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.09049, 0.58659, 0), NumberSequenceKeypoint.new(0.25307, 0.75978, 0), NumberSequenceKeypoint.new(0.67331, 0.93296, 0), NumberSequenceKeypoint.new(1, 1, 0)}), VelocityInheritance=0, WindAffectsDrag=false, ZOffset=0, Texture="rbxassetid://9544354287"}, a={EmitCount=12, EmitDelay=0}}
			}}
		}}
	}},
}

local REANIMATE_SOURCE = [[

local Vector3_101 = Vector3.new(1, 0, 1)
local netless_Y = Vector3.new(0, 25.1, 0)
local function getNetlessVelocity(realPartVelocity)
    local mag = realPartVelocity.Magnitude
    if (mag > 1) and (mag < 100) then
        local unit = realPartVelocity.Unit
        if (unit.Y > 0.25) or (unit.Y < -0.75) then
            return realPartVelocity * (25.1 / realPartVelocity.Y)
        end
        realPartVelocity = unit * 125
    end
    return (realPartVelocity * Vector3_101) + netless_Y
end
local simradius = "shp"

local healthHide = true
local noclipAllParts = false
local antiragdoll = true
local newanimate = true
local discharscripts = true
local R15toR6 = true
local hatcollide = false
local humState16 = true
local addtools = false
local hedafterneck = true
local loadtime = game:GetService("Players").RespawnTime + 0.5
local method = 3

local alignmode = 4

local flingpart = "HumanoidRootPart"

local lp = game:GetService("Players").LocalPlayer
local rs = game:GetService("RunService")
local stepped = rs.Stepped
local heartbeat = rs.Heartbeat
local renderstepped = rs.RenderStepped
local sg = game:GetService("StarterGui")
local ws = game:GetService("Workspace")
local cf = CFrame.new
local v3 = Vector3.new
local v3_0 = v3(0, 0, 0)
local inf = math.huge

local c = lp.Character

if not (c and c.Parent) then
    return
end

c:GetPropertyChangedSignal("Parent"):Connect(function()
    if not (c and c.Parent) then
        c = nil
    end
end)

local function gp(parent, name, className)
    if typeof(parent) == "Instance" then
        for i, v in pairs(parent:GetChildren()) do
            if (v.Name == name) and v:IsA(className) then
                return v
            end
        end
    end
    return nil
end

if type(getNetlessVelocity) ~= "function" then
    getNetlessVelocity = nil
end

local fenv = getfenv()
local shp = fenv.sethiddenproperty or fenv.set_hidden_property or fenv.set_hidden_prop or fenv.sethiddenprop
local ssr = fenv.setsimulationradius or fenv.set_simulation_radius or fenv.set_sim_radius or fenv.setsimradius or fenv.set_simulation_rad or fenv.setsimulationrad
local ino = fenv.isnetworkowner or fenv.is_network_owner or fenv.isnetowner or fenv.is_net_owner

if (alignmode == 4) and (not ino) then
    alignmode = 2
end

local physp = PhysicalProperties.new(0.01, 0, 1, 0, 0)
local function align(Part0, Part1)

    local att0 = Instance.new("Attachment")
    att0.Orientation = v3_0
    att0.Position = v3_0
    att0.Name = "att0_" .. Part0.Name
    local att1 = Instance.new("Attachment")
    att1.Orientation = v3_0
    att1.Position = v3_0
    att1.Name = "att1_" .. Part1.Name

    if alignmode == 4 then

        local con = nil
        local rot, angles = math.rad(0.05), CFrame.Angles
        con1 = heartbeat:Connect(function()
            if Part0 and Part1 and att1 then
                if ino(Part0) then
                    Part0.CFrame = Part1.CFrame * att1.CFrame * angles(0, 0, rot)
                    rot = -rot
                end
            else
                con:Disconnect()
            end
        end)

    else

        Part0.CustomPhysicalProperties = physp
        if (alignmode == 1) or (alignmode == 2) then
            local ape = Instance.new("AlignPosition", att0)
            ape.ApplyAtCenterOfMass = false
            ape.MaxForce = inf
            ape.MaxVelocity = inf
            ape.ReactionForceEnabled = false
            ape.Responsiveness = 200
            ape.Attachment1 = att1
            ape.Attachment0 = att0
            ape.Name = "AlignPositionRtrue"
            ape.RigidityEnabled = true
        end

        if (alignmode == 2) or (alignmode == 3) then
            local apd = Instance.new("AlignPosition", att0)
            apd.ApplyAtCenterOfMass = false
            apd.MaxForce = inf
            apd.MaxVelocity = inf
            apd.ReactionForceEnabled = false
            apd.Responsiveness = 200
            apd.Attachment1 = att1
            apd.Attachment0 = att0
            apd.Name = "AlignPositionRfalse"
            apd.RigidityEnabled = false
        end

        local ao = Instance.new("AlignOrientation", att0)
        ao.MaxAngularVelocity = inf
        ao.MaxTorque = inf
        ao.PrimaryAxisOnly = false
        ao.ReactionTorqueEnabled = false
        ao.Responsiveness = 200
        ao.Attachment1 = att1
        ao.Attachment0 = att0
        ao.RigidityEnabled = false

    end

    if getNetlessVelocity then
        local vel = Part0.Velocity
        local con0, con1 = nil, nil
        if alignmode == 4 then
            con0 = stepped:Connect(function(_, delta)
                if not (Part0 and Part1) then return con0:Disconnect() and con1:Disconnect() end
                Part0.RotVelocity = Part1.RotVelocity
            end)
            con1 = heartbeat:Connect(function()
                if not (Part0 and Part1) then return con0:Disconnect() and con1:Disconnect() end
                Part0.Velocity = getNetlessVelocity(Part1.Velocity)
            end)
        else
            con0 = renderstepped:Connect(function()
                if not (Part0 and Part1) then return con0:Disconnect() and con1:Disconnect() end
                Part0.Velocity = vel
            end)
            con1 = heartbeat:Connect(function()
                if not (Part0 and Part1) then return con0:Disconnect() and con1:Disconnect() end
                vel = Part0.Velocity
                Part0.Velocity = getNetlessVelocity(Part1.Velocity)
            end)
        end
    end

    att0:GetPropertyChangedSignal("Parent"):Connect(function()
        Part0 = att0.Parent
        if not Part0:IsA("BasePart") then
            att0 = nil
            Part0 = nil
        end
    end)
    att0.Parent = Part0

    att1:GetPropertyChangedSignal("Parent"):Connect(function()
        Part1 = att1.Parent
        if not Part1:IsA("BasePart") then
            att1 = nil
            Part1 = nil
        end
    end)
    att1.Parent = Part1
end

local function respawnrequest()
    local ccfr = ws.CurrentCamera.CFrame
    local c = lp.Character
    lp.Character = nil
    lp.Character = c
    local con = nil
    con = ws.CurrentCamera.Changed:Connect(function(prop)
        if (prop ~= "Parent") and (prop ~= "CFrame") then
            return
        end
        ws.CurrentCamera.CFrame = ccfr
        con:Disconnect()
    end)
end

local destroyhum = (method == 4) or (method == 5)
local breakjoints = (method == 0) or (method == 4)
local antirespawn = (method == 0) or (method == 2) or (method == 3)

hatcollide = hatcollide and (method == 0)

addtools = addtools and gp(lp, "Backpack", "Backpack")

if shp and (simradius == "shp") then
    spawn(function()
        while c and heartbeat:Wait() do
            shp(lp, "SimulationRadius", inf)
        end
    end)
elseif ssr and (simradius == "ssr") then
    spawn(function()
        while c and heartbeat:Wait() do
            ssr(inf)
        end
    end)
end

antiragdoll = antiragdoll and function(v)
    if v:IsA("HingeConstraint") or v:IsA("BallSocketConstraint") then
        v.Parent = nil
    end
end

if antiragdoll then
    for i, v in pairs(c:GetDescendants()) do
        antiragdoll(v)
    end
    c.DescendantAdded:Connect(antiragdoll)
end

if antirespawn then
    respawnrequest()
end

if method == 0 then
    wait(loadtime)
    if not c then
        return
    end
end

if discharscripts then
    for i, v in pairs(c:GetChildren()) do
        if v:IsA("LocalScript") then
            v.Disabled = true
        end
    end
elseif newanimate then
    local animate = gp(c, "Animate", "LocalScript")
    if animate and (not animate.Disabled) then
        animate.Disabled = true
    else
        newanimate = false
    end
end

if addtools then
    for i, v in pairs(addtools:GetChildren()) do
        if v:IsA("Tool") then
            v.Parent = c
        end
    end
end

pcall(function()
    settings().Physics.AllowSleep = false
    settings().Physics.PhysicsEnvironmentalThrottle = Enum.EnviromentalPhysicsThrottle.Disabled
end)

local OLDscripts = {}

for i, v in pairs(c:GetDescendants()) do
    if v.ClassName == "Script" then
        table.insert(OLDscripts, v)
    end
end

local scriptNames = {}

for i, v in pairs(c:GetDescendants()) do
    if v:IsA("BasePart") then
        local newName = tostring(i)
        local exists = true
        while exists do
            exists = false
            for i, v in pairs(OLDscripts) do
                if v.Name == newName then
                    exists = true
                end
            end
            if exists then
                newName = newName .. "_"
            end
        end
        table.insert(scriptNames, newName)
        Instance.new("Script", v).Name = newName
    end
end

c.Archivable = true
local hum = c:FindFirstChildOfClass("Humanoid")
if hum then
    for i, v in pairs(hum:GetPlayingAnimationTracks()) do
        v:Stop()
    end
end
local cl = c:Clone()
if hum and humState16 then
    hum:ChangeState(Enum.HumanoidStateType.Physics)
    if destroyhum then
        wait(1.6)
    end
end
if hum and hum.Parent and destroyhum then
    hum:Destroy()
end

if not c then
    return
end

local head = gp(c, "Head", "BasePart")
local torso = gp(c, "Torso", "BasePart") or gp(c, "UpperTorso", "BasePart")
local root = gp(c, "HumanoidRootPart", "BasePart")
if hatcollide and c:FindFirstChildOfClass("Accessory") then
    local anything = c:FindFirstChildOfClass("BodyColors") or gp(c, "Health", "Script")
    if not (torso and root and anything) then
        return
    end
    torso:Destroy()
    root:Destroy()
    anything:Destroy()
end

local model = Instance.new("Model", c)
model:GetPropertyChangedSignal("Parent"):Connect(function()
    if not (model and model.Parent) then
        model = nil
    end
end)

for i, v in pairs(c:GetChildren()) do
    if v ~= model then
        if addtools and v:IsA("Tool") then
            for i1, v1 in pairs(v:GetDescendants()) do
                if v1 and v1.Parent and v1:IsA("BasePart") then
                    local bv = Instance.new("BodyVelocity", v1)
                    bv.Velocity = v3_0
                    bv.MaxForce = v3(1000, 1000, 1000)
                    bv.P = 1250
                    bv.Name = "bv_" .. v.Name
                end
            end
        end
        v.Parent = model
    end
end

if breakjoints then
    model:BreakJoints()
else
    if head and torso then
        for i, v in pairs(model:GetDescendants()) do
            if v:IsA("JointInstance") then
                local save = false
                if (v.Part0 == torso) and (v.Part1 == head) then
                    save = true
                end
                if (v.Part0 == head) and (v.Part1 == torso) then
                    save = true
                end
                if save then
                    if hedafterneck then
                        hedafterneck = v
                    end
                else
                    v:Destroy()
                end
            end
        end
    end
    if method == 3 then
        task.delay(loadtime, pcall, model.BreakJoints, model)
    end
end

for i, v in pairs(cl:GetChildren()) do
    v.Parent = c
end
cl:Destroy()

local uncollide, noclipcon = nil, nil
if noclipAllParts then
    uncollide = function()
        if c then
            for i, v in pairs(c:GetDescendants()) do
                if v:IsA("BasePart") then
                    v.CanCollide = false
                end
            end
        else
            noclipcon:Disconnect()
        end
    end
else
    uncollide = function()
        if model then
            for i, v in pairs(model:GetDescendants()) do
                if v:IsA("BasePart") then
                    v.CanCollide = false
                end
            end
        else
            noclipcon:Disconnect()
        end
    end
end
noclipcon = stepped:Connect(uncollide)
uncollide()

for i, scr in pairs(model:GetDescendants()) do
    if (scr.ClassName == "Script") and table.find(scriptNames, scr.Name) then
        local Part0 = scr.Parent
        if Part0:IsA("BasePart") then
            for i1, scr1 in pairs(c:GetDescendants()) do
                if (scr1.ClassName == "Script") and (scr1.Name == scr.Name) and (not scr1:IsDescendantOf(model)) then
                    local Part1 = scr1.Parent
                    if (Part1.ClassName == Part0.ClassName) and (Part1.Name == Part0.Name) then
                        align(Part0, Part1)
                        scr:Destroy()
                        scr1:Destroy()
                        break
                    end
                end
            end
        end
    end
end

for i, v in pairs(c:GetDescendants()) do
    if v and v.Parent and (not v:IsDescendantOf(model)) then
        if v:IsA("Decal") then
            v.Transparency = 1
        elseif v:IsA("BasePart") then
            v.Transparency = 1
            v.Anchored = false
        elseif v:IsA("ForceField") then
            v.Visible = false
        elseif v:IsA("Sound") then
            v.Playing = false
        elseif v:IsA("BillboardGui") or v:IsA("SurfaceGui") or v:IsA("ParticleEmitter") or v:IsA("Fire") or v:IsA("Smoke") or v:IsA("Sparkles") then
            v.Enabled = false
        end
    end
end

if newanimate then
    local animate = gp(c, "Animate", "LocalScript")
    if animate then
        animate.Disabled = false
    end
end

if addtools then
    for i, v in pairs(c:GetChildren()) do
        if v:IsA("Tool") then
            v.Parent = addtools
        end
    end
end

local hum0, hum1 = model:FindFirstChildOfClass("Humanoid"), c:FindFirstChildOfClass("Humanoid")
if hum0 then
    hum0:GetPropertyChangedSignal("Parent"):Connect(function()
        if not (hum0 and hum0.Parent) then
            hum0 = nil
        end
    end)
end
if hum1 then
    hum1:GetPropertyChangedSignal("Parent"):Connect(function()
        if not (hum1 and hum1.Parent) then
            hum1 = nil
        end
    end)

    ws.CurrentCamera.CameraSubject = hum1
    local camSubCon = nil
    local function camSubFunc()
        camSubCon:Disconnect()
        if c and hum1 then
            ws.CurrentCamera.CameraSubject = hum1
        end
    end
    camSubCon = renderstepped:Connect(camSubFunc)
    if hum0 then
        hum0:GetPropertyChangedSignal("Jump"):Connect(function()
            if hum1 then
                hum1.Jump = hum0.Jump
            end
        end)
    else
        respawnrequest()
    end
end

local rb = Instance.new("BindableEvent", c)
rb.Event:Connect(function()
    rb:Destroy()
    sg:SetCore("ResetButtonCallback", true)
    if destroyhum then
        if c then c:BreakJoints() end
        return
    end
    if model and hum0 and (hum0.Health > 0) then
        model:BreakJoints()
        hum0.Health = 0
    end
    if antirespawn then
        respawnrequest()
    end
end)
sg:SetCore("ResetButtonCallback", rb)

spawn(function()
    while wait() and c do
        if hum0 and hum1 then
            hum1.Jump = hum0.Jump
        end
    end
    sg:SetCore("ResetButtonCallback", true)
end)

R15toR6 = R15toR6 and hum1 and (hum1.RigType == Enum.HumanoidRigType.R15)
if R15toR6 then
    local part = gp(c, "HumanoidRootPart", "BasePart") or gp(c, "UpperTorso", "BasePart") or gp(c, "LowerTorso", "BasePart") or gp(c, "Head", "BasePart") or c:FindFirstChildWhichIsA("BasePart")
    if part then
        local cfr = part.CFrame
        local R6parts = {
            head = {
                Name = "Head",
                Size = v3(2, 1, 1),
                R15 = {
                    Head = 0
                }
            },
            torso = {
                Name = "Torso",
                Size = v3(2, 2, 1),
                R15 = {
                    UpperTorso = 0.2,
                    LowerTorso = -0.8
                }
            },
            root = {
                Name = "HumanoidRootPart",
                Size = v3(2, 2, 1),
                R15 = {
                    HumanoidRootPart = 0
                }
            },
            leftArm = {
                Name = "Left Arm",
                Size = v3(1, 2, 1),
                R15 = {
                    LeftHand = -0.849,
                    LeftLowerArm = -0.174,
                    LeftUpperArm = 0.415
                }
            },
            rightArm = {
                Name = "Right Arm",
                Size = v3(1, 2, 1),
                R15 = {
                    RightHand = -0.849,
                    RightLowerArm = -0.174,
                    RightUpperArm = 0.415
                }
            },
            leftLeg = {
                Name = "Left Leg",
                Size = v3(1, 2, 1),
                R15 = {
                    LeftFoot = -0.85,
                    LeftLowerLeg = -0.29,
                    LeftUpperLeg = 0.49
                }
            },
            rightLeg = {
                Name = "Right Leg",
                Size = v3(1, 2, 1),
                R15 = {
                    RightFoot = -0.85,
                    RightLowerLeg = -0.29,
                    RightUpperLeg = 0.49
                }
            }
        }
        for i, v in pairs(c:GetChildren()) do
            if v:IsA("BasePart") then
                for i1, v1 in pairs(v:GetChildren()) do
                    if v1:IsA("Motor6D") then
                        v1.Part0 = nil
                    end
                end
            end
        end
        part.Archivable = true
        for i, v in pairs(R6parts) do
            local part = part:Clone()
            part:ClearAllChildren()
            part.Name = v.Name
            part.Size = v.Size
            part.CFrame = cfr
            part.Anchored = false
            part.Transparency = 1
            part.CanCollide = false
            for i1, v1 in pairs(v.R15) do
                local R15part = gp(c, i1, "BasePart")
                local att = gp(R15part, "att1_" .. i1, "Attachment")
                if R15part then
                    local weld = Instance.new("Weld", R15part)
                    weld.Name = "Weld_" .. i1
                    weld.Part0 = part
                    weld.Part1 = R15part
                    weld.C0 = cf(0, v1, 0)
                    weld.C1 = cf(0, 0, 0)
                    R15part.Massless = true
                    R15part.Name = "R15_" .. i1
                    R15part.Parent = part
                    if att then
                        att.Parent = part
                        att.Position = v3(0, v1, 0)
                    end
                end
            end
            part.Parent = c
            R6parts[i] = part
        end
        local R6joints = {
            neck = {
                Parent = R6parts.torso,
                Name = "Neck",
                Part0 = R6parts.torso,
                Part1 = R6parts.head,
                C0 = cf(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, -0),
                C1 = cf(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, -0)
            },
            rootJoint = {
                Parent = R6parts.root,
                Name = "RootJoint" ,
                Part0 = R6parts.root,
                Part1 = R6parts.torso,
                C0 = cf(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, -0),
                C1 = cf(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, -0)
            },
            rightShoulder = {
                Parent = R6parts.torso,
                Name = "Right Shoulder",
                Part0 = R6parts.torso,
                Part1 = R6parts.rightArm,
                C0 = cf(1, 0.5, 0, 0, 0, 1, 0, 1, -0, -1, 0, 0),
                C1 = cf(-0.5, 0.5, 0, 0, 0, 1, 0, 1, -0, -1, 0, 0)
            },
            leftShoulder = {
                Parent = R6parts.torso,
                Name = "Left Shoulder",
                Part0 = R6parts.torso,
                Part1 = R6parts.leftArm,
                C0 = cf(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
                C1 = cf(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
            },
            rightHip = {
                Parent = R6parts.torso,
                Name = "Right Hip",
                Part0 = R6parts.torso,
                Part1 = R6parts.rightLeg,
                C0 = cf(1, -1, 0, 0, 0, 1, 0, 1, -0, -1, 0, 0),
                C1 = cf(0.5, 1, 0, 0, 0, 1, 0, 1, -0, -1, 0, 0)
            },
            leftHip = {
                Parent = R6parts.torso,
                Name = "Left Hip" ,
                Part0 = R6parts.torso,
                Part1 = R6parts.leftLeg,
                C0 = cf(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
                C1 = cf(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
            }
        }
        for i, v in pairs(R6joints) do
            local joint = Instance.new("Motor6D")
            for prop, val in pairs(v) do
                joint[prop] = val
            end
            R6joints[i] = joint
        end
        if hum1 then
            hum1.RigType = Enum.HumanoidRigType.R6
            hum1.HipHeight = 0
        end
    end
end

local torso1 = torso
torso = gp(c, "Torso", "BasePart") or ((not R15toR6) and gp(c, torso.Name, "BasePart"))
if (typeof(hedafterneck) == "Instance") and head and torso and torso1 then
    local conNeck = nil
    local conTorso = nil
    local contorso1 = nil
    local aligns = {}
    local function enableAligns()
        conNeck:Disconnect()
        conTorso:Disconnect()
        conTorso1:Disconnect()
        for i, v in pairs(aligns) do
            v.Enabled = true
        end
    end
    conNeck = hedafterneck.Changed:Connect(function(prop)
        if table.find({"Part0", "Part1", "Parent"}, prop) then
            enableAligns()
        end
    end)
    conTorso = torso:GetPropertyChangedSignal("Parent"):Connect(enableAligns)
    conTorso1 = torso1:GetPropertyChangedSignal("Parent"):Connect(enableAligns)
    for i, v in pairs(head:GetDescendants()) do
        if v:IsA("AlignPosition") or v:IsA("AlignOrientation") then
            i = tostring(i)
            aligns[i] = v
            v:GetPropertyChangedSignal("Parent"):Connect(function()
                aligns[i] = nil
            end)
            v.Enabled = false
        end
    end
end

local flingpart0 = gp(model, flingpart, "BasePart") or gp(gp(model, flingpart, "Accessory"), "Handle", "BasePart")
local flingpart1 = gp(c, flingpart, "BasePart") or gp(gp(c, flingpart, "Accessory"), "Handle", "BasePart")

local fling = function() end
if flingpart0 and flingpart1 then
    flingpart0:GetPropertyChangedSignal("Parent"):Connect(function()
        if not (flingpart0 and flingpart0.Parent) then
            flingpart0 = nil
            fling = function() end
        end
    end)
    flingpart0.Archivable = true
    flingpart1:GetPropertyChangedSignal("Parent"):Connect(function()
        if not (flingpart1 and flingpart1.Parent) then
            flingpart1 = nil
            fling = function() end
        end
    end)
    local att0 = gp(flingpart0, "att0_" .. flingpart0.Name, "Attachment")
    local att1 = gp(flingpart1, "att1_" .. flingpart1.Name, "Attachment")
    if att0 and att1 then
        att0:GetPropertyChangedSignal("Parent"):Connect(function()
            if not (att0 and att0.Parent) then
                att0 = nil
                fling = function() end
            end
        end)
        att1:GetPropertyChangedSignal("Parent"):Connect(function()
            if not (att1 and att1.Parent) then
                att1 = nil
                fling = function() end
            end
        end)
        local lastfling = nil
        local mouse = lp:GetMouse()
        fling = function(target, duration, rotVelocity)
            if typeof(target) == "Instance" then
                if target:IsA("BasePart") then
                    target = target.Position
                elseif target:IsA("Model") then
                    target = gp(target, "HumanoidRootPart", "BasePart") or gp(target, "Torso", "BasePart") or gp(target, "UpperTorso", "BasePart") or target:FindFirstChildWhichIsA("BasePart")
                    if target then
                        target = target.Position
                    else
                        return
                    end
                elseif target:IsA("Humanoid") then
                    target = target.Parent
                    if not (target and target:IsA("Model")) then
                        return
                    end
                    target = gp(target, "HumanoidRootPart", "BasePart") or gp(target, "Torso", "BasePart") or gp(target, "UpperTorso", "BasePart") or target:FindFirstChildWhichIsA("BasePart")
                    if target then
                        target = target.Position
                    else
                        return
                    end
                else
                    return
                end
            elseif typeof(target) == "CFrame" then
                target = target.Position
            elseif typeof(target) ~= "Vector3" then
                target = mouse.Hit
                if target then
                    target = target.Position
                else
                    return
                end
            end
            if target.Y < ws.FallenPartsDestroyHeight + 5 then
                target = v3(target.X, ws.FallenPartsDestroyHeight + 5, target.Z)
            end
            lastfling = target
            if type(duration) ~= "number" then
                duration = tonumber(duration) or 0.5
            end
            if typeof(rotVelocity) ~= "Vector3" then
                rotVelocity = v3(20000, 20000, 20000)
            end
            if not (target and flingpart0 and flingpart1 and att0 and att1) then
                return
            end
            local flingpart = flingpart0:Clone()
            flingpart.Transparency = 1
            flingpart.CanCollide = false
            flingpart.Name = "flingpart_" .. flingpart0.Name
            flingpart.Anchored = true
            flingpart.Velocity = v3_0
            flingpart.RotVelocity = v3_0
            flingpart.Position = target
            flingpart:GetPropertyChangedSignal("Parent"):Connect(function()
                if not (flingpart and flingpart.Parent) then
                    flingpart = nil
                end
            end)
            flingpart.Parent = flingpart1
            if flingpart0.Transparency > 0.5 then
                flingpart0.Transparency = 0.5
            end
            att1.Parent = flingpart
            local con = nil
            local rotchg = v3(0, rotVelocity.Unit.Y * -1000, 0)
            con = heartbeat:Connect(function(delta)
                if target and (lastfling == target) and flingpart and flingpart0 and flingpart1 and att0 and att1 then
                    flingpart.Orientation += rotchg * delta
                    flingpart0.RotVelocity = rotVelocity
                else
                    con:Disconnect()
                end
            end)
            if alignmode ~= 4 then
                local con = nil
                con = renderstepped:Connect(function()
                    if flingpart0 and target then
                        flingpart0.RotVelocity = v3_0
                    else
                        con:Disconnect()
                    end
                end)
            end
            wait(duration)
            if lastfling ~= target then
                if flingpart then
                    if att1 and (att1.Parent == flingpart) then
                        att1.Parent = flingpart1
                    end
                    flingpart:Destroy()
                end
                return
            end
            target = nil
            if not (flingpart and flingpart0 and flingpart1 and att0 and att1) then
                return
            end
            flingpart0.RotVelocity = v3_0
            att1.Parent = flingpart1
            if flingpart then
                flingpart:Destroy()
            end
        end
    end
    _G.Fling = fling
end
]]

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local realRequire = require

local SHARED = (function()
	local ok, g = pcall(function()
		return getgenv()
	end)
	if ok and type(g) == "table" then
		return g
	end
	return nil
end)()

if SHARED then
	local prev = SHARED.__R6Movement
	if type(prev) == "table" and type(prev.unload) == "function" then
		pcall(prev.unload)
	end
end

local function log(...)
	if CONFIG.Verbose then
		__r6m_noop()
	end
end

local REAL_GLOBALS = {}
do
	local candidates = {}
	pcall(function() table.insert(candidates, getgenv()) end)
	pcall(function() table.insert(candidates, getfenv(1)) end)
	table.insert(candidates, _G)
	for _, t in ipairs(candidates) do
		if type(t) == "table" and t.task ~= nil and t.Instance ~= nil then
			REAL_GLOBALS = t
			break
		end
	end
	if REAL_GLOBALS.task == nil then
		for _, t in ipairs(candidates) do
			if type(t) == "table" then
				REAL_GLOBALS = t
				break
			end
		end
	end
end

local FALLBACK_ENV
pcall(function()
	FALLBACK_ENV = getfenv(1)
end)

local function envIndex(_, k)
	local v = REAL_GLOBALS[k]
	if v ~= nil then
		return v
	end
	if FALLBACK_ENV and FALLBACK_ENV ~= REAL_GLOBALS then
		return FALLBACK_ENV[k]
	end
	return nil
end

local MY_TOKEN = {}
local function isOwner()
	return SHARED ~= nil and type(SHARED.__R6Movement) == "table" and SHARED.__R6Movement.token == MY_TOKEN
end

if SHARED then
	SHARED.__R6Movement = { token = MY_TOKEN }
end

do
	local gc = REAL_GLOBALS and REAL_GLOBALS.getconnections
	if type(gc) == "function" then
		local function killFrom(signal)
			pcall(function()
				for _, c in ipairs(gc(signal)) do
					local fn = c.Function
					if type(fn) == "function" then
						local ok, src = pcall(function()
							return debug.info(fn, "s")
						end)
						local match = false
						if ok and type(src) == "string" then
							match = string.find(src, "R6Movement", 1, true) ~= nil
								or string.find(src, "R6M_", 1, true) ~= nil
						end
						if match then
							pcall(function()
								c:Disconnect()
							end)
						end
					end
				end
			end)
		end

		pcall(function()
			local Lighting = game:GetService("Lighting")
			for _, e in ipairs(Lighting:GetChildren()) do
				if e.Name == "DeathColorCorrection" or e.Name == "DeathBlur" then
					e:Destroy()
				end
			end
		end)
		killFrom(RunService.RenderStepped)
		killFrom(RunService.Heartbeat)
		killFrom(RunService.Stepped)
		pcall(function()
			killFrom(LocalPlayer.CharacterAdded)
		end)

		local ch = LocalPlayer.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if hum then
			for _, name in ipairs({
				"StateChanged", "Running", "Climbing", "GettingUp", "FreeFalling",
				"FallingDown", "Seated", "PlatformStanding", "Swimming", "Jumping", "Died", "HealthChanged",
			}) do
				pcall(function()
					killFrom(hum[name])
				end)
			end
			pcall(function()
				killFrom(hum:GetPropertyChangedSignal("WalkSpeed"))
			end)
		end
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
		if hrp then
			pcall(function()
				killFrom(hrp:GetAttributeChangedSignal("IsLanding"))
			end)
		end
	end
end

local function exfunc(name)
	local f = REAL_GLOBALS and REAL_GLOBALS[name]
	if type(f) == "function" then
		return f
	end
	return nil
end

local CUSTOM_ANIM_FILES = {

	Crouching = "01_CrouchIdle.json",
	CrouchWalk = "02_CrouchWalk.json",
	CrouchToCrawl = "03_CrouchToCrawl.json",
	CrawlIdle = "04_CrawlIdle.json",
	CrawlWalk = "05_CrawlWalk.json",
	CrawlToCrouch = "06_CrawlToCrouch.json",

	Idle = "07_Idle.json",
	Walk = "08_Walk.json",
	Run = "09_Run.json",
	Climb = "10_Climb.json",
	Fall = "11_Fall.json",
	Jump = "12_Jump.json",
	Sit = "13_Sit.json",
	FallLong = "14_FallLong.json",
	LandSmall = "15_LandSmall.json",
	LandNormal = "16_LandNormal.json",
}

local ANIM_BY_ID = {
	["77181920794051"] = "Idle",
	["125038208630708"] = "Walk",
	["96383664079896"] = "Run",
	["132969691712833"] = "Climb",
	["71277689201143"] = "Fall",
	["123602498784037"] = "Jump",
	["178130996"] = "Sit",
	["139926249685852"] = "FallLong",
	["106589219571750"] = "LandSmall",
	["87548732833386"] = "LandNormal",
	["99310824682831"] = "Crouching",
	["75389389155590"] = "CrouchWalk",
	["112601350268211"] = "CrouchToCrawl",
	["73311533107544"] = "CrawlIdle",
	["95112663243010"] = "CrawlWalk",
	["83587230625164"] = "CrawlToCrouch",
}

local animJson = {}

local function decodeAnimJson(content)
	if type(content) ~= "string" or #content < 2 then
		return nil
	end
	local ok0, HttpService = pcall(function()
		return game:GetService("HttpService")
	end)
	if not ok0 or not HttpService then
		return nil
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(content)
	end)
	if not ok or type(data) ~= "table" or type(data.keys) ~= "table" or #data.keys == 0 then
		return nil
	end
	for _, k in ipairs(data.keys) do
		if type(k) ~= "table" or type(k[1]) ~= "number" or type(k[2]) ~= "table" then
			return nil
		end
	end
	return data
end

local function normalizeAnimData(data)

	local keys = data.keys
	local last = {}
	local firstNonEmpty
	for _, k in ipairs(keys) do
		local poses = k[2]
		if type(poses) == "table" then
			for pn, cf in pairs(last) do
				if poses[pn] == nil then
					poses[pn] = cf
				end
			end
			for pn, cf in pairs(poses) do
				last[pn] = cf
			end
			if not firstNonEmpty and next(poses) then
				firstNonEmpty = poses
			end
		end
	end
	if firstNonEmpty then
		for _, k in ipairs(keys) do
			local poses = k[2]
			if type(poses) == "table" and not next(poses) then
				for pn, cf in pairs(firstNonEmpty) do
					poses[pn] = cf
				end
			end
		end
	end
	return data
end

local function prepareAnimFiles()
	local total = 0
	for _ in pairs(CUSTOM_ANIM_FILES) do
		total = total + 1
	end
	if not CONFIG.UseLocalAnimations then
		__r6m_noop()
		return
	end

	local folder = CONFIG.AssetFolder
	local isfile = exfunc("isfile")
	local readfile = exfunc("readfile")
	local writefile = exfunc("writefile")
	local makefolder = exfunc("makefolder")

	if makefolder then
		local running = ""
		for _, part in ipairs(string.split(folder, "/")) do
			running = running == "" and part or (running .. "/" .. part)
			pcall(makefolder, running)
		end
	end

	local present, downloaded, failed = 0, 0, 0
	for name, file in pairs(CUSTOM_ANIM_FILES) do
		local path = folder .. "/" .. file
		local data

		if readfile then
			local ok, content = pcall(readfile, path)
			if ok and type(content) == "string" and #content > 0 then
				data = decodeAnimJson(content)
				if data then
					animJson[name] = normalizeAnimData(data)
					present = present + 1
				end
			end
		end

		if not data then
			local got = false
			if CONFIG.AssetBaseURL ~= "" and writefile then
				for attempt = 1, 2 do
					local url = CONFIG.AssetBaseURL .. file
					local ok, content = pcall(function()
						return game:HttpGet(url)
					end)
					if ok and type(content) == "string" and #content > 0 then
						local parsed = decodeAnimJson(content)
						if parsed then
							parsed = normalizeAnimData(parsed)
							if pcall(writefile, path, content) then
								animJson[name] = parsed
								downloaded = downloaded + 1
								got = true
								break
							end
						end
					end
				end
			end
			if not got then
				failed = failed + 1
			end
		end
	end

	__r6m_noop()
end

if CONFIG.Verbose then
	pcall(prepareAnimFiles)
else
	local ok, err = pcall(prepareAnimFiles)
	if not ok then
		__r6m_noop()
	end
end

local built = {}

local function buildNode(node, parent)
	local inst = Instance.new(node.c)
	inst.Name = node.n

	if node.p then
		for k, v in pairs(node.p) do
			local ok = pcall(function()
				inst[k] = v
			end)
			if not ok then
				log("property failed", node.n, k)
			end
		end
	end
	if node.a then
		for k, v in pairs(node.a) do
			pcall(function()
				inst:SetAttribute(k, v)
			end)
		end
	end
	if node.s then
		inst:SetAttribute("R6M_Source", node.s)
	end
	if node.i then
		built[node.i] = inst
	end
	if node.ch then
		for _, child in ipairs(node.ch) do
			buildNode(child, inst)
		end
	end

	inst.Parent = parent
	return inst
end

local function applyRefs(node)
	local inst = node.i and built[node.i]
	if inst and node.r then
		for k, id in pairs(node.r) do
			local target = built[id]
			if target then
				pcall(function()
					inst[k] = target
				end)
			end
		end
	end
	if node.ch then
		for _, child in ipairs(node.ch) do
			applyRefs(child)
		end
	end
end

local root = Instance.new("Folder")
root.Name = "R6Movement"
root.Parent = ReplicatedStorage

for _, node in ipairs(NODES) do
	buildNode(node, root)
end
for _, node in ipairs(NODES) do
	applyRefs(node)
end

local rsFolder = built[1]
local soundFolder = built[2]
local guiFolder = built[3]
local persistentFolder = built[4]
local charTemplateFolder = built[5]

soundFolder.Name = "R6Movement_Sound"
soundFolder.Parent = SoundService

local ourGuis = {}
for _, gui in ipairs(guiFolder:GetChildren()) do
	pcall(function()
		gui.ResetOnSpawn = false
	end)
	gui.Parent = PlayerGui
	table.insert(ourGuis, gui)
end

local function newBus(name)
	local ev = Instance.new("BindableEvent")
	ev.Name = name
	ev.Parent = rsFolder
	return ev
end
local playerDiedEvent = newBus("PlayerDied")
local whiteFadeInEvent = newBus("WhiteFadeIn")
local whiteFadeOutEvent = newBus("WhiteFadeOut")

local function makeBag()
	local bag = { conns = {}, threads = {}, actions = {}, steps = {} }
	function bag.cleanup()
		for i = #bag.conns, 1, -1 do
			local c = bag.conns[i]
			bag.conns[i] = nil
			pcall(function() c:Disconnect() end)
		end
		for i = #bag.threads, 1, -1 do
			local t = bag.threads[i]
			bag.threads[i] = nil
			pcall(task.cancel, t)
		end
		for i = #bag.steps, 1, -1 do
			local name = bag.steps[i]
			bag.steps[i] = nil
			pcall(function() RunService:UnbindFromRenderStep(name) end)
		end
		for i = #bag.actions, 1, -1 do
			local name = bag.actions[i]
			bag.actions[i] = nil
			pcall(function() ContextActionService:UnbindAction(name) end)
		end
	end
	return bag
end

local function wrapSignal(sig, bag)
	return setmetatable({}, {
		__index = function(_, k)
			if k == "Connect" then
				return function(_, fn)
					local conn = sig:Connect(fn)
					if bag then
						table.insert(bag.conns, conn)
					end
					return conn
				end
			elseif k == "Once" then
				return function(_, fn)
					local conn
					conn = sig:Connect(function(...)
						pcall(function() conn:Disconnect() end)
						return fn(...)
					end)
					if bag then
						table.insert(bag.conns, conn)
					end
					return conn
				end
			elseif k == "Wait" then
				return function(_)
					return sig:Wait()
				end
			end
			local v = sig[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(sig, ...)
				end
			end
			return v
		end,
	})
end

local function wrapInstance(inst, bag, overrides)
	return setmetatable({}, {
		__index = function(_, k)
			if overrides and overrides[k] ~= nil then
				return overrides[k]
			end
			local ok, v = pcall(function()
				return inst[k]
			end)
			if not ok then
				return nil
			end
			if typeof(v) == "RBXScriptSignal" then
				return wrapSignal(v, bag)
			end
			if type(v) == "function" then
				if k == "BindToRenderStep" then
					return function(_, name, priority, fn)
						if bag then
							table.insert(bag.steps, name)
						end
						return v(inst, name, priority, fn)
					end
				elseif k == "BindAction" or k == "BindActionAtPriority" then
					return function(_, name, ...)
						if bag then
							table.insert(bag.actions, name)
						end
						return v(inst, name, ...)
					end
				elseif k == "UnbindAction" then
					return function(_, name)
						if bag then
							for i = #bag.actions, 1, -1 do
								if bag.actions[i] == name then
									table.remove(bag.actions, i)
								end
							end
						end
						return v(inst, name)
					end
				end
				return function(_, ...)
					return v(inst, ...)
				end
			end
			return v
		end,
	})
end

local function makeFolderProxy(folder, bag)
	return setmetatable({}, {
		__index = function(_, k)
			local child = folder:FindFirstChild(k)
			if child then
				return child
			end
			local ok, v = pcall(function()
				return folder[k]
			end)
			if not ok then
				return nil
			end
			if typeof(v) == "RBXScriptSignal" then
				return wrapSignal(v, bag)
			end
			if type(v) == "function" then
				return function(_, ...)
					return v(folder, ...)
				end
			end
			return v
		end,
	})
end

local function makeGameProxy(bag)
	local services = {
		ReplicatedStorage = makeFolderProxy(rsFolder, bag),
		SoundService = makeFolderProxy(soundFolder, bag),
		Players = wrapInstance(Players, bag, { LocalPlayer = wrapInstance(LocalPlayer, bag) }),
		RunService = wrapInstance(RunService, bag),
		UserInputService = wrapInstance(UserInputService, bag),
		ContextActionService = wrapInstance(ContextActionService, bag),
	}
	return setmetatable({}, {
		__index = function(_, k)
			if k == "GetService" then
				return function(_, name)
					local s = services[name]
					if s then
						return s
					end
					local ok, svc = pcall(function()
						return game:GetService(name)
					end)
					if ok then
						return svc
					end
					return nil
				end
			end
			local ok, v = pcall(function()
				return game[k]
			end)
			if ok then
				return v
			end
			return nil
		end,
	})
end

local sessionBag = makeBag()
local moduleCache = {}
local makeEnv

local function compileSource(src, chunkname, env)
	if type(setfenv) == "function" then
		local fn = loadstring(src, chunkname)
		if fn and pcall(setfenv, fn, env) then
			return fn
		end
	end
	local prelude =
		"local __E = ...\n"
		.. "local script, require, game, workspace, task, __R6LoadAnimation, __R6CustomAnim, __r6m_noop =\n"
		.. "    __E.script, __E.require, __E.game, __E.workspace, __E.task, __E.__R6LoadAnimation, __E.__R6CustomAnim, __E.__r6m_noop\n"
	local fn = loadstring(prelude .. src, chunkname)
	if not fn then
		return nil
	end
	return function()
		return fn(env)
	end
end

local CLASSIC_FALLBACK = {
	["77181920794051"] = 180435571,
	["125038208630708"] = 180426354,
	["96383664079896"] = 180426354,
	["132969691712833"] = 180436334,
	["71277689201143"] = 180436148,
	["123602498784037"] = 125750702,
	["178130996"] = 178130996,
	["139926249685852"] = 180436148,
}

local animChosen = {}
for num, id in pairs(CLASSIC_FALLBACK) do
	animChosen[num] = "rbxassetid://" .. id
end

local function animNumber(id)
	return tostring(id):match("(%d+)$")
end

local POSE_JOINTS = {
	Torso = { "HumanoidRootPart", "RootJoint" },
	Head = { "Torso", "Neck" },
	["Left Arm"] = { "Torso", "Left Shoulder" },
	["Right Arm"] = { "Torso", "Right Shoulder" },
	["Left Leg"] = { "Torso", "Left Hip" },
	["Right Leg"] = { "Torso", "Right Hip" },
}

local function cfFromArray(a)
	return CFrame.new(a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9], a[10], a[11], a[12])
end

local function samplePoses(data, t)
	local keys = data.keys
	local n = #keys
	if n == 1 then
		return keys[1][2]
	end
	if t <= keys[1][1] then
		return keys[1][2]
	end
	if t >= keys[n][1] then
		return keys[n][2]
	end
	local lo, hi = 1, n
	while lo + 1 < hi do
		local mid = math.floor((lo + hi) / 2)
		if keys[mid][1] <= t then
			lo = mid
		else
			hi = mid
		end
	end
	local t0, t1 = keys[lo][1], keys[hi][1]
	local a = (t1 > t0) and ((t - t0) / (t1 - t0)) or 0
	return keys[lo][2], keys[hi][2], a
end

local customPlayer = { character = nil, motors = nil, baseC0 = nil, baseC1 = nil }
local customTracks = {}
local customOrder = 0

local R6_DEFAULT_JOINTS = {
	["HumanoidRootPart/RootJoint"] = {
		CFrame.new(0, 0, 0) * CFrame.fromOrientation(-math.pi / 2, -math.pi, 0),
		CFrame.new(0, 0, 0) * CFrame.fromOrientation(-math.pi / 2, -math.pi, 0),
	},
	["Torso/Neck"] = {
		CFrame.new(0, 1, 0) * CFrame.fromOrientation(-math.pi / 2, -math.pi, 0),
		CFrame.new(0, -0.5, 0) * CFrame.fromOrientation(-math.pi / 2, -math.pi, 0),
	},
	["Torso/Left Shoulder"] = {
		CFrame.new(-1, 0.5, 0) * CFrame.fromOrientation(0, -math.pi / 2, 0),
		CFrame.new(0.5, 0.5, 0) * CFrame.fromOrientation(0, -math.pi / 2, 0),
	},
	["Torso/Right Shoulder"] = {
		CFrame.new(1, 0.5, 0) * CFrame.fromOrientation(0, math.pi / 2, 0),
		CFrame.new(-0.5, 0.5, 0) * CFrame.fromOrientation(0, math.pi / 2, 0),
	},
	["Torso/Left Hip"] = {
		CFrame.new(-1, -1, 0) * CFrame.fromOrientation(0, -math.pi / 2, 0),
		CFrame.new(-0.5, 1, 0) * CFrame.fromOrientation(0, -math.pi / 2, 0),
	},
	["Torso/Right Hip"] = {
		CFrame.new(1, -1, 0) * CFrame.fromOrientation(0, math.pi / 2, 0),
		CFrame.new(0.5, 1, 0) * CFrame.fromOrientation(0, math.pi / 2, 0),
	},
}

local function captureBaseC0(character)
	if not character then
		return
	end
	local torso = character:FindFirstChild("Torso")
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not torso or not hrp then
		return
	end
	local defs = {
		{ hrp, "RootJoint", "HumanoidRootPart" },
		{ torso, "Neck", "Torso" },
		{ torso, "Left Shoulder", "Torso" },
		{ torso, "Right Shoulder", "Torso" },
		{ torso, "Left Hip", "Torso" },
		{ torso, "Right Hip", "Torso" },
	}
	local motors, baseC0, baseC1 = {}, {}, {}
	for _, d in ipairs(defs) do
		local parent, name, prefix = d[1], d[2], d[3]
		local m = parent:FindFirstChild(name)
		if m and m:IsA("Motor6D") then
			local key = prefix .. "/" .. name
			motors[key] = m
			local fixed = R6_DEFAULT_JOINTS[key]
			if fixed then
				baseC0[key] = fixed[1]
				baseC1[key] = fixed[2]
			else
				baseC0[key] = m.C0
				baseC1[key] = m.C1
			end
		end
	end
	customPlayer.character = character
	customPlayer.motors = motors
	customPlayer.baseC0 = baseC0
	customPlayer.baseC1 = baseC1
end

local function stopEngineCoreTracks()
	local character = LocalPlayer.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
		if t.IsPlaying and t.Priority == Enum.AnimationPriority.Core then
			pcall(function()
				t:Stop(0.1)
			end)
		end
	end
end

local function newCustomTrack(name)
	local data = animJson[name]
	local track = {
		Name = name,
		IsPlaying = false,
		Looped = true,
		Length = (data and tonumber(data.len)) or 0,
		Speed = 1,
		Priority = Enum.AnimationPriority.Core,
		_t = 0,
		_weight = 0,
		_target = 0,
		_fade = 0,
		_fadeStart = 0,
		_fadeFrom = 0,
		_stopCallbacks = {},
		_order = 0,
	}
	local function fireStopped()
		local cbs = track._stopCallbacks
		track._stopCallbacks = {}
		for _, fn in ipairs(cbs) do
			pcall(fn)
		end
	end
	track.Stopped = {}
	function track.Stopped:Connect(fn)
		table.insert(track._stopCallbacks, fn)
		return {
			Disconnect = function() end,
		}
	end

	track.KeyframeReached = {}
	function track.KeyframeReached:Connect(fn)
		return {
			Disconnect = function() end,
		}
	end
	function track:Destroy()
		self.IsPlaying = false
		self._target = 0
		self._weight = 0
		self._fade = 0
		self._dead = true
		self._stoppedFired = true
	end
	function track:Play(fade)
		fade = fade or 0
		self._t = 0
		self._weight = 0
		self._target = 1
		self._fade = fade
		self._fadeFrom = 0
		self._fadeStart = tick()
		self._dead = false
		self._stoppedFired = false
		self.IsPlaying = true
		customOrder = customOrder + 1
		self._order = customOrder
		if not table.find(customTracks, self) then
			table.insert(customTracks, self)
		end
		stopEngineCoreTracks()
	end
	function track:Stop(fade)
		fade = fade or 0

		self.IsPlaying = false
		self._target = 0
		self._fade = fade
		self._fadeFrom = self._weight or 0
		self._fadeStart = tick()
		if fade <= 0 then
			self._weight = 0
			self._dead = true
			if not self._stoppedFired then
				self._stoppedFired = true
				fireStopped()
			end
		end
	end
	function track:AdjustSpeed(speed)
		self.Speed = speed or 1
	end
	return track
end

local function createCustomAnim(name)
	if animJson[name] then
		return newCustomTrack(name)
	end
	return nil
end

local __stepStats = { calls = 0, any = 0, err = nil }
local __wasCustomActive = false

local function stepCustomTracks(dt)
	if not isOwner() then
		return
	end
	__stepStats.calls = __stepStats.calls + 1
	if #customTracks == 0 then
		return
	end

	local character = LocalPlayer.Character
	if not character then
		return
	end
	if character ~= customPlayer.character or not customPlayer.motors then
		captureBaseC0(character)
	end
	if not customPlayer.motors or not customPlayer.character then
		return
	end

	local acc = {}
	local anyActive = false

	table.sort(customTracks, function(a, b)
		return (a._order or 0) < (b._order or 0)
	end)

	for _, tr in ipairs(customTracks) do
		if tr._fade and tr._fade > 0 then
			local a = math.clamp((tick() - tr._fadeStart) / tr._fade, 0, 1)
			tr._weight = tr._fadeFrom + (tr._target - tr._fadeFrom) * a
			if a >= 1 then
				tr._fade = 0
			end
		else
			tr._weight = tr._target
		end

		local data = animJson[tr.Name]
		local w = tr._weight or 0
		local active = tr.IsPlaying or (tr._fade and tr._fade > 0)
		if active and data then
			local len = tonumber(data.len) or 0
			local p1, p2, alpha = samplePoses(data, tr._t)
			if w > 0 and p1 then
				anyActive = true
				for poseName, arr1 in pairs(p1) do
					local joint = POSE_JOINTS[poseName]
					if joint then
						local key = joint[1] .. "/" .. joint[2]
						local cf = cfFromArray(arr1)
						if p2 and p2[poseName] then
							cf = cf:Lerp(cfFromArray(p2[poseName]), alpha or 0)
						end
						if acc[key] then
							acc[key] = acc[key]:Lerp(cf, w)
						else
							acc[key] = cf
						end
					end
				end
			end

			if tr.IsPlaying and len > 0.01 then
				tr._t = tr._t + dt * (tr.Speed or 1)
				if tr._t < 0 and tr.Looped then
					tr._t = tr._t % len
				end
				if tr._t >= len then
					if tr.Looped then
						tr._t = tr._t % len
					else
						tr._t = len
						tr.IsPlaying = false
						tr._target = 0
						tr._weight = 0
						tr._fade = 0
						tr._dead = true
						if not tr._stoppedFired then
							tr._stoppedFired = true
							local cbs = tr._stopCallbacks
							tr._stopCallbacks = {}
							for _, fn in ipairs(cbs) do
								pcall(fn)
							end
						end
					end
				end
			end
		end

		if not tr.IsPlaying and (tr._weight or 0) <= 0.001 then
			tr._dead = true
			if not tr._stoppedFired then
				tr._stoppedFired = true
				local cbs = tr._stopCallbacks
				tr._stopCallbacks = {}
				for _, fn in ipairs(cbs) do
					pcall(fn)
				end
			end
		end
	end

	local motors, baseC1 = customPlayer.motors, customPlayer.baseC1
	for key, motor in pairs(motors) do
		local cf = acc[key]
		if cf then
			motor.C1 = baseC1[key] * cf:Inverse()
		else
			motor.C1 = baseC1[key]
		end
	end

	if anyActive then
		__stepStats.any = __stepStats.any + 1
	end
	local hrp = customPlayer.character:FindFirstChild("HumanoidRootPart")
	if hrp then
		if hrp:GetAttribute("R6M_CustomAnim") ~= anyActive then
			hrp:SetAttribute("R6M_CustomAnim", anyActive)
		end
	end
	__wasCustomActive = anyActive

	for i = #customTracks, 1, -1 do
		if customTracks[i]._dead then
			table.remove(customTracks, i)
		end
	end
end

local __lastStepErr
local stepConn = RunService.RenderStepped:Connect(function(dt)
	local ok, err = pcall(stepCustomTracks, dt)
	if not ok then
		__stepStats.err = tostring(err)
		if err ~= __lastStepErr then
			__lastStepErr = err
			__r6m_noop()
		end
	end
end)

local function loadAnimation(humanoid, anim)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local num = anim and animNumber(anim.AnimationId)

	if num then
		local name = ANIM_BY_ID[num]
		if name and animJson[name] then
			return newCustomTrack(name)
		end
	end

	if num and animChosen[num] and anim.AnimationId ~= animChosen[num] then
		local copy = anim:Clone()
		copy.AnimationId = animChosen[num]
		anim = copy
	end
	return animator:LoadAnimation(anim)
end

local function wrapTask(bag)
	return setmetatable({}, {
		__index = function(_, k)
			if k == "spawn" or k == "defer" or k == "delay" then
				return function(...)
					local t = task[k](...)
					if bag and type(t) == "thread" then
						table.insert(bag.threads, t)
					end
					return t
				end
			end
			return task[k]
		end,
	})
end

local function requireShim(mod)
	if type(mod) == "table" then
		return mod
	end

	local src, cacheKey
	if typeof(mod) == "Instance" then
		local sid = mod:GetAttribute("R6M_Source")
		if sid then
			src = SOURCES[sid]
			cacheKey = sid
		end
	end

	if not src then

		local ok, res = pcall(realRequire, mod)
		if ok then
			return res
		end
		error("R6Movement: require() 收到没有源码的模块: " .. tostring(mod), 2)
	end

	local cached = moduleCache[cacheKey]
	if cached ~= nil then
		return cached
	end

	local env = makeEnv(mod, sessionBag)
	local fn = compileSource(src, "R6M_" .. tostring(mod.Name), env)
	if not fn then
		error("R6Movement: 模块编译失败: " .. tostring(mod.Name), 2)
	end
	local result = fn()
	if result == nil then
		result = true
	end
	moduleCache[cacheKey] = result
	return result
end

makeEnv = function(scriptInst, bag)
	local env = {
		script = scriptInst,
		game = makeGameProxy(bag),
		workspace = workspace,
		require = requireShim,
		task = wrapTask(bag),
		__R6LoadAnimation = loadAnimation,
		__R6CustomAnim = createCustomAnim,
		__r6m_noop = __r6m_noop,
	}
	return setmetatable(env, { __index = envIndex })
end

local function runScript(scriptInst, bag)
	local sid = scriptInst:GetAttribute("R6M_Source")
	local src = sid and SOURCES[sid]
	if not src then
		return
	end

	local env = makeEnv(scriptInst, bag)
	local fn = compileSource(src, "R6M_" .. tostring(scriptInst.Name), env)
	if not fn then
		__r6m_noop()
		return
	end

	local thread = task.spawn(function()
		local ok, err = xpcall(fn, function(e)
			return tostring(e) .. "\n" .. debug.traceback()
		end)
		if not ok then
			__r6m_noop()
		end
	end)
	if bag then
		table.insert(bag.threads, thread)
	end
end

for _, scriptInst in ipairs(persistentFolder:GetChildren()) do
	if scriptInst:IsA("LocalScript") then
		if scriptInst.Name == "DeathScreenUI" and not CONFIG.DeathScreen then

		else
			runScript(scriptInst, sessionBag)
		end
	end
end

local charTemplates = {}
for _, child in ipairs(charTemplateFolder:GetChildren()) do
	table.insert(charTemplates, child)
end

local charBag = nil
local deaths = 0
local awaitingRespawn = false

local function killDefaultAnimate(character)
	if not CONFIG.DisableDefaultAnimate then
		return
	end
	local function check(inst)
		if inst:IsA("LocalScript") and inst.Name == "Animate" then
			pcall(function()
				inst.Disabled = true
			end)
		end
	end
	for _, d in ipairs(character:GetDescendants()) do
		check(d)
	end
	pcall(function()
		character.ChildAdded:Connect(check)
	end)
end

local noCollideGroupReady = false
local function setupNoCollisionLocal(character)
	if not CONFIG.NoCollisionLocal then
		return
	end
	local ok = pcall(function()
		local PhysicsService = game:GetService("PhysicsService")
		if not noCollideGroupReady then
			pcall(function()
				PhysicsService:RegisterCollisionGroup("R6M_NoCollide")
			end)
			PhysicsService:CollisionGroupSetCollidable("R6M_NoCollide", "R6M_NoCollide", false)
			noCollideGroupReady = true
		end
		for _, d in ipairs(character:GetDescendants()) do
			if d:IsA("BasePart") then
				pcall(function()
					d.CollisionGroup = "R6M_NoCollide"
				end)
			end
		end
	end)
	if not ok then
		log("NoCollisionLocal setup failed")
	end
end

local reanimateStarted = false
local function runReanimate()
	if reanimateStarted or not CONFIG.Reanimate then
		return false
	end
	if type(REANIMATE_SOURCE) ~= "string" or #REANIMATE_SOURCE < 100 then
		return false
	end
	reanimateStarted = true
	local fn = loadstring(REANIMATE_SOURCE, "R6Movement_Reanimate")
	if not fn then
		__r6m_noop()
		return false
	end
	local ok, err = xpcall(fn, function(e)
		return tostring(e) .. "\n" .. debug.traceback()
	end)
	if not ok then
		__r6m_noop()
		return false
	end
	__r6m_noop()
	return true
end

local __handledChar = nil

local function onCharacterAdded(character)
	if not isOwner() then
		return
	end

	if character == __handledChar then
		return
	end
	__handledChar = character
	if charBag then
		charBag.cleanup()
		charBag = nil
	end
	charBag = makeBag()

	killDefaultAnimate(character)

	if awaitingRespawn then
		awaitingRespawn = false
		task.delay(0.5, function()
			pcall(function()
				whiteFadeOutEvent:Fire()
			end)
		end)
	end

	if not (character:FindFirstChild("Torso") and character:FindFirstChild("HumanoidRootPart")) then
		__r6m_noop()
		return
	end

	if CONFIG.Reanimate and not reanimateStarted then
		pcall(runReanimate)

		pcall(killDefaultAnimate, character)
	end

	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end

	pcall(function()
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then
			for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
				if t.Priority == Enum.AnimationPriority.Core then
					t:Stop(0)
					t:Destroy()
				end
			end
		end
	end)

	for i = #customTracks, 1, -1 do
		customTracks[i] = nil
	end
	__wasCustomActive = false
	pcall(captureBaseC0, character)

	if CONFIG.HeadSizeFix then
		local head = character:FindFirstChild("Head")
		if head then
			pcall(function()
				head.Size = Vector3.new(1, 1, 1)
			end)
		end
		pcall(function()
			humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
		end)
	end

	setupNoCollisionLocal(character)

	for _, child in ipairs(character:GetChildren()) do
		if typeof(child) == "Instance" then
			local n = child.Name
			if (n:sub(1, 4) == "R6M_" and child:IsA("LocalScript"))
				or n == "ViewModel" or n == "LeftRay" or n == "RightRay" then
				pcall(function()
					child:Destroy()
				end)
			end
		end
	end

	for _, template in ipairs(charTemplates) do
		local clone = template:Clone()
		clone.Parent = character
		if clone:IsA("LocalScript") then
			runScript(clone, charBag)
		end
	end

	if CONFIG.DeathScreen then
		humanoid.Died:Connect(function()
			deaths = deaths + 1
			pcall(function()
				playerDiedEvent:Fire(4.5, deaths)
			end)
			task.delay(4.5, function()
				pcall(function()
					whiteFadeInEvent:Fire()
				end)
			end)
			awaitingRespawn = true
		end)
	end

end

if LocalPlayer.Character then
	task.spawn(onCharacterAdded, LocalPlayer.Character)
end
LocalPlayer.CharacterAdded:Connect(onCharacterAdded)

local SCRIPT_GUIS = { "PixelHealthGui", "PixelStaminaGui", "DamageVignette", "DeathScreenGui", "R6M_Vignette", "R6M_FrostVignette" }

local function clearDeathEffects()
	pcall(function()
		local Lighting = game:GetService("Lighting")
		for _, e in ipairs(Lighting:GetChildren()) do
			if e.Name == "DeathColorCorrection" or e.Name == "DeathBlur" then
				e:Destroy()
			end
		end
	end)
end

local function unload()
	pcall(function() stepConn:Disconnect() end)

	pcall(function()
		local motors, baseC0, baseC1 = customPlayer.motors, customPlayer.baseC0, customPlayer.baseC1
		if motors and baseC0 and baseC1 then
			for key, motor in pairs(motors) do
				if motor and motor.Parent then
					pcall(function()
						motor.C0 = baseC0[key]
						motor.C1 = baseC1[key]
					end)
				end
			end
		end
	end)
	pcall(function() sessionBag.cleanup() end)
	pcall(function()
		if charBag then charBag.cleanup() end
	end)
	for _, gui in ipairs(ourGuis) do
		pcall(function() gui:Destroy() end)
	end
	for _, name in ipairs(SCRIPT_GUIS) do
		local g = PlayerGui:FindFirstChild(name)
		if g then
			pcall(function() g:Destroy() end)
		end
	end
	pcall(function() root:Destroy() end)
	pcall(function() soundFolder:Destroy() end)
	clearDeathEffects()

	pcall(function()
		local ch = LocalPlayer.Character
		if ch then
			for _, child in ipairs(ch:GetChildren()) do
				if typeof(child) == "Instance" then
					local n = child.Name
					if (n:sub(1, 4) == "R6M_" and child:IsA("LocalScript"))
						or n == "ViewModel" or n == "LeftRay" or n == "RightRay" then
						child:Destroy()
					end
				end
			end
		end
	end)

	pcall(function()
		local ch = LocalPlayer.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = 16
			hum.JumpPower = 50
			hum.CameraOffset = Vector3.new(0, 0, 0)
		end
		local cam = workspace.CurrentCamera
		if cam then cam.FieldOfView = 70 end
	end)

	pcall(function()
		local ch = LocalPlayer.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
				pcall(function()
					t:Stop(0)
					t:Destroy()
				end)
			end
		end
		if ch then
			for _, d in ipairs(ch:GetDescendants()) do
				if d:IsA("LocalScript") and d.Name == "Animate" then
					pcall(function()
						d.Disabled = false
					end)
				end
			end
		end
	end)
	pcall(function()
		for _, e in ipairs({ playerDiedEvent, whiteFadeInEvent, whiteFadeOutEvent }) do
			e:Destroy()
		end
	end)
	if SHARED and SHARED.__R6Movement and SHARED.__R6Movement.unload == unload then
		SHARED.__R6Movement = nil
	end
end

if SHARED then
	SHARED.__R6Movement = {
		unload = unload,
		config = CONFIG,
		token = MY_TOKEN,
		version = "1.0.0",
		debug = function()
			local list = {}
			for _, tr in ipairs(customTracks) do
				table.insert(list, {
					name = tr.Name,
					playing = tr.IsPlaying,
					weight = tr._weight,
					t = tr._t,
					speed = tr.Speed,
					looped = tr.Looped,
					dead = tr._dead,
					fade = tr._fade,
				})
			end
			local jsonCount = 0
			for _ in pairs(animJson) do
				jsonCount = jsonCount + 1
			end
			local motorCount = 0
			if customPlayer.motors then
				for _ in pairs(customPlayer.motors) do
					motorCount = motorCount + 1
				end
			end
			local c = customPlayer.character
			local same = c ~= nil and c == LocalPlayer.Character
			local hrpAttr = nil
			if c then
				local h = c:FindFirstChild("HumanoidRootPart")
				hrpAttr = h and h:GetAttribute("R6M_CustomAnim")
			end
			local baseCount = 0
			if customPlayer.baseC0 then
				for _ in pairs(customPlayer.baseC0) do
					baseCount = baseCount + 1
				end
			end
			return {
				json = jsonCount,
				motors = motorCount,
				base = baseCount,
				sameChar = same,
				hrpAttr = hrpAttr,
				charName = c and c.Name,
				curName = LocalPlayer.Character and LocalPlayer.Character.Name,
				tracks = list,
				calls = __stepStats.calls,
				any = __stepStats.any,
				err = __stepStats.err,
			}
		end,
	}
end

__r6m_noop()

do
	local watchedChar = nil
	local watchedHRP = nil
	local function poll()
		while true do
			if not isOwner() then
				return
			end
			local ch = LocalPlayer.Character
			if ch then
				if watchedChar == nil then
					watchedChar = ch
					watchedHRP = ch:FindFirstChild("HumanoidRootPart")
				else
					local hrp = ch:FindFirstChild("HumanoidRootPart")
					local respawned = false
					if ch ~= watchedChar then

						respawned = true
					elseif watchedHRP and hrp and hrp ~= watchedHRP then

						local oldStillInside = false
						if watchedHRP.Parent then
							local p = watchedHRP
							while p do
								if p == ch then
									oldStillInside = true
									break
								end
								p = p.Parent
							end
						end
						respawned = not oldStillInside
					end
					if respawned then
						__r6m_noop()
						pcall(unload)
						return
					end
				end
			end
			task.wait(0.15)
		end
	end
	task.spawn(poll)
end
