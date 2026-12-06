--!strict

--
-- SORRY FOR THESE COMMENTS IM KINDA A FORGETFUL PERSON HAHA
--

export type CameraState = "THIRD_PERSON" | "ENTERING_FIRST_PERSON" | "FIRST_PERSON_ACTIVE" | "LEAVING_FIRST_PERSON"

export type ScanMode = "BIO_SCAN" | "OBJECT_SCAN" | "ENV_SCAN"
export type ScanModeName = ScanMode

export type IdentitySource = "EXPLICIT_ID" | "REGISTRY_KEY" | "SPATIAL_TENTATIVE" | "UNRESOLVED"

export type IdentityRecord = {
	id: string,
	source: IdentitySource,
	isTentative: boolean,
	canMerge: boolean,
}

export type IdentityContext = {
	position: Vector3?,
	tag: string?,
}

export type SnapshotPrimitive = string | number | boolean | nil

export type SnapshotArray = { SnapshotValue }

export type SnapshotDictionary = { [string]: SnapshotValue }

export type SnapshotValue = SnapshotPrimitive | SnapshotArray | SnapshotDictionary

export type SnapshotRecord = {
	data: SnapshotValue,
	isFrozen: boolean,
	hadInstanceOrUnsupported: boolean,
}

export type LifecycleScope = string

export type DisconnectFn = () -> ()

export type StateChangedCallback = (newState: CameraState, prevState: CameraState) -> ()

export type PresentationChangedCallback = (active: boolean) -> ()

export type PreservedModuleRegistry = {
	RegisterPreserved: (self: any, key: string, moduleRef: unknown) -> (),
	GetPreserved: (self: any, key: string) -> unknown,
}

export type LifecycleResourceTracker = {
	TrackConnection: (self: any, conn: RBXScriptConnection, scope: LifecycleScope?) -> RBXScriptConnection,
	TrackThread: (self: any, co: thread, scope: LifecycleScope?) -> thread,
	TrackTween: (self: any, tween: Tween, scope: LifecycleScope?) -> Tween,
	TrackInstance: (self: any, inst: Instance, scope: LifecycleScope?) -> Instance,
	CleanupScope: (self: any, scope: LifecycleScope) -> (),
	CleanupAll: (self: any, preserveRegistered: boolean?) -> (),
}

export type SessionRunCounterContract = {
	RecordExecutionStart: (self: any) -> number,
	GetRunCount: (self: any) -> number,
	IsFirstRun: (self: any) -> boolean,
}

export type CameraModeDetectorContract = {
	Start: (self: any) -> (),
	Stop: (self: any) -> (),
	SetSuspended: (self: any, suspended: boolean) -> (),
	GetCameraState: (self: any) -> CameraState,
	IsFirstPerson: (self: any) -> boolean,
	OnStateChanged: (self: any, handler: StateChangedCallback) -> DisconnectFn,
}

export type CameraPresentationControllerContract = {
	Start: (self: any) -> (),
	Stop: (self: any) -> (),
	GetState: (self: any) -> CameraState,
}

export type VisorShellContract = {
	Mount: (self: any, parent: Instance) -> (),
	SetFrameVisible: (self: any, visible: boolean) -> (),
	SetMode: (self: any, mode: ScanMode) -> (),
	Destroy: (self: any) -> (),
}

export type VisorActivationContract = {
	PlayEnter: (self: any) -> (),
	PlayExit: (self: any) -> (),
	Reset: (self: any) -> (),
	Destroy: (self: any) -> (),
}

export type SystemBootstrapContract = {
	Initialize: (self: any) -> (),
	RestartSystem: (self: any) -> (),
	Shutdown: (self: any) -> (),
}

export type CoreGuiToggleMap = {
	[EnumItem]: boolean,
}

export type VisorConfigTable = {
	Camera: {
		FirstPersonEnterDistance: number,
		FirstPersonExitDistance: number,
		TransitionDebounceSeconds: number,
		HysteresisHoldSeconds: number,
		SuspendOnScriptableCamera: boolean,
		SuspendOnMissingCamera: boolean,
		SuspendOnMissingCharacter: boolean,
	},
	CoreGui: {
		ConditionalRestore: boolean,
		TargetStates: CoreGuiToggleMap,
	},
	Identity: {
		ExplicitIdAttributes: { string },
		RegistryKeyAttribute: string,
		AllowTentativeSpatialFallback: boolean,
		SpatialBucketSize: number,
	},
	Serialization: {
		RecursiveFreeze: boolean,
		StripInstanceReferences: boolean,
		IncludeInstanceMetadata: boolean,
		UnsupportedValueMarker: string,
		CyclicTableMarker: string,
	},
	Lifecycle: {
		DefaultScope: string,
		BootstrapScope: string,
		CharacterScope: string,
		CameraScope: string,
		VisorScope: string,
	},
	Shell: {
		StartVisible: boolean,
		DefaultModeName: string,
	},
}

export type Stage1Modules = {
	VisorConfig: any,
	VisorTypes: any,
	ScanIdentity: any,
	SnapshotSerializer: any,
	SessionRunCounter: any,
	LifecycleManager: any,
	CameraModeDetector: any,
	CameraPresentationController: any,
	VisorShell: any,
	VisorActivation: any,
}

type NodeOutcome = {
	kind: "NIL" | "OMITTED" | "VALUE",
	value: SnapshotValue,
}

type ScopeBucket = {
	connections: { [RBXScriptConnection]: boolean },
	threads: { [thread]: boolean },
	tweens: { [Tween]: boolean },
	instances: { [Instance]: boolean },
}

type ModuleLoader = (req: (name: string) -> any) -> any

--
-- INTERNAL MODULE SHIT AND STUFF
--

local MODULE_LOADERS: { [string]: ModuleLoader } = {}
local MODULE_CACHE: { [string]: any } = {}
local LOADING_STACK: { [string]: boolean } = {}

local function requireModule(name: string): any
	local cached = MODULE_CACHE[name]
	if cached ~= nil then
		return cached
	end

	if LOADING_STACK[name] then
		error(string.format("Circular module dependency detected while requiring '%s'", name), 2)
	end

	local loader = MODULE_LOADERS[name]
	if type(loader) ~= "function" then
		error(string.format("Unknown bundled module '%s'", name), 2)
	end

	LOADING_STACK[name] = true
	local ok, result = pcall(loader, requireModule)
	LOADING_STACK[name] = nil

	if not ok then
		error(string.format("Failed loading module '%s': %s", name, tostring(result)), 2)
	end

	MODULE_CACHE[name] = result
	return result
end

--
-- SHARED MODULES
--

MODULE_LOADERS["VisorConfig"] = function(_req: (name: string) -> any): any
	local VisorConfig: VisorConfigTable = {
		Camera = {
			FirstPersonEnterDistance = 0.75,
			FirstPersonExitDistance = 1.25,
			TransitionDebounceSeconds = 0.08,
			HysteresisHoldSeconds = 0.12,
			SuspendOnScriptableCamera = true,
			SuspendOnMissingCamera = true,
			SuspendOnMissingCharacter = true,
		},
		CoreGui = {
			ConditionalRestore = true,
			TargetStates = {
				[Enum.CoreGuiType.Health] = false,
				[Enum.CoreGuiType.Backpack] = false,
				[Enum.CoreGuiType.PlayerList] = false,
				[Enum.CoreGuiType.EmotesMenu] = false,
			},
		},
		Identity = {
			ExplicitIdAttributes = { "ScanId", "VisorId", "TargetId" },
			RegistryKeyAttribute = "VisorRegistryKey",
			AllowTentativeSpatialFallback = true,
			SpatialBucketSize = 4.0,
		},
		Serialization = {
			RecursiveFreeze = true,
			StripInstanceReferences = true,
			IncludeInstanceMetadata = false,
			UnsupportedValueMarker = "<UNSUPPORTED>",
			CyclicTableMarker = "<CYCLIC_REF>",
		},
		Lifecycle = {
			DefaultScope = "Default",
			BootstrapScope = "Bootstrap",
			CharacterScope = "Character",
			CameraScope = "Camera",
			VisorScope = "Visor",
		},
		Shell = {
			StartVisible = false,
			DefaultModeName = "BIO_SCAN",
		},
	}

	local function deepFreeze<T>(tbl: T): T
		if type(tbl) ~= "table" then
			return tbl
		end

		local anyTbl: { [any]: any } = tbl
		for _, value in pairs(anyTbl) do
			if type(value) == "table" and not table.isfrozen(value) then
				deepFreeze(value)
			end
		end

		if not table.isfrozen(tbl) then
			table.freeze(tbl)
		end

		return tbl
	end

	return deepFreeze(VisorConfig)
end

MODULE_LOADERS["VisorTypes"] = function(_req: (name: string) -> any): any
	return {}
end

MODULE_LOADERS["ScanIdentity"] = function(req: (name: string) -> any): any
	local VisorConfig = req("VisorConfig")
	local _ = req("VisorTypes")

	local ScanIdentity = {}

	local function normalizeNonEmptyString(value: unknown): string?
		if type(value) == "string" then
			local trimmed = string.match(value, "^%s*(.-)%s*$")
			if trimmed and #trimmed > 0 then
				return trimmed
			end
		elseif type(value) == "number" then
			if value == value and math.abs(value) ~= math.huge then
				return tostring(value)
			end
		end
		return nil
	end

	local function readAttributeSafe(inst: Instance, attrName: string): string?
		local ok, rawValue = pcall(function()
			return inst:GetAttribute(attrName)
		end)
		if not ok then
			return nil
		end
		return normalizeNonEmptyString(rawValue)
	end

	local function readRawField(tbl: { [unknown]: unknown }, key: unknown): unknown
		local ok, value = pcall(rawget, tbl, key)
		if not ok then
			return nil
		end
		return value
	end

	local function extractPosition(candidate: unknown, context: IdentityContext?): Vector3?
		if context and typeof(context.position) == "Vector3" then
			return context.position
		end

		if typeof(candidate) == "Instance" then
			if candidate:IsA("BasePart") then
				return candidate.Position
			elseif candidate:IsA("Model") then
				local ok, pivot = pcall(function()
					return candidate:GetPivot()
				end)
				if ok and typeof(pivot) == "CFrame" then
					return pivot.Position
				end
			end
		end

		return nil
	end

	local function quantizeAxis(coord: number, bucketSize: number): number
		local safeBucket = if bucketSize > 0 then bucketSize else 4.0
		return math.floor(coord / safeBucket)
	end

	local function buildTentativeSpatialKey(pos: Vector3, bucketSize: number, tag: string?): string
		local bx = quantizeAxis(pos.X, bucketSize)
		local by = quantizeAxis(pos.Y, bucketSize)
		local bz = quantizeAxis(pos.Z, bucketSize)
		local prefix = if tag and #tag > 0 then tag else "spatial"
		return string.format("tentative:%s:%d:%d:%d", prefix, bx, by, bz)
	end

	function ScanIdentity.Resolve(candidate: unknown, context: IdentityContext?): IdentityRecord
		local idCfg = VisorConfig.Identity

		if typeof(candidate) == "Instance" then
			for _, attrName in ipairs(idCfg.ExplicitIdAttributes) do
				local explicitId = readAttributeSafe(candidate, attrName)
				if explicitId then
					return {
						id = "id:" .. explicitId,
						source = "EXPLICIT_ID",
						isTentative = false,
						canMerge = true,
					}
				end
			end

			local registryKey = readAttributeSafe(candidate, idCfg.RegistryKeyAttribute)
			if registryKey then
				return {
					id = "reg:" .. registryKey,
					source = "REGISTRY_KEY",
					isTentative = false,
					canMerge = true,
				}
			end
		elseif type(candidate) == "table" then
			local tbl: { [unknown]: unknown } = candidate
			for _, keyName in ipairs(idCfg.ExplicitIdAttributes) do
				local explicitId = normalizeNonEmptyString(readRawField(tbl, keyName))
				if explicitId then
					return {
						id = "id:" .. explicitId,
						source = "EXPLICIT_ID",
						isTentative = false,
						canMerge = true,
					}
				end
			end

			local registryKey = normalizeNonEmptyString(readRawField(tbl, idCfg.RegistryKeyAttribute))
			if registryKey then
				return {
					id = "reg:" .. registryKey,
					source = "REGISTRY_KEY",
					isTentative = false,
					canMerge = true,
				}
			end
		end

		if idCfg.AllowTentativeSpatialFallback then
			local pos = extractPosition(candidate, context)
			if pos then
				local contextTag = if context then normalizeNonEmptyString(context.tag) else nil
				return {
					id = buildTentativeSpatialKey(pos, idCfg.SpatialBucketSize, contextTag),
					source = "SPATIAL_TENTATIVE",
					isTentative = true,
					canMerge = false,
				}
			end
		end

		return {
			id = "",
			source = "UNRESOLVED",
			isTentative = true,
			canMerge = false,
		}
	end

	return ScanIdentity
end

MODULE_LOADERS["SnapshotSerializer"] = function(req: (name: string) -> any): any
	local VisorConfig = req("VisorConfig")
	local _ = req("VisorTypes")

	local SnapshotSerializer = {}

	local function safeRawGet(tbl: { [any]: any }, key: unknown): (boolean, unknown)
		return pcall(rawget, tbl, key)
	end

	local function safeNext(tbl: { [any]: any }, key: unknown): (boolean, unknown, unknown)
		local ok, nextKey, nextVal = pcall(next, tbl, key)
		if not ok then
			return false, nil, nil
		end
		return true, nextKey, nextVal
	end

	local function deepFreezeValue(
		value: SnapshotValue,
		seenFrozen: { [table]: boolean }
	): (SnapshotValue, boolean)
		if type(value) ~= "table" then
			return value, true
		end

		local tbl: { [any]: any } = value
		if seenFrozen[tbl] then
			return value, table.isfrozen(tbl)
		end
		seenFrozen[tbl] = true

		local allFrozen = true
		local currentKey: unknown = nil
		while true do
			local okNext, k, v = safeNext(tbl, currentKey)
			if not okNext then
				allFrozen = false
				break
			end
			if k == nil then
				break
			end
			currentKey = k

			if type(v) == "table" then
				local childVal: SnapshotValue = v
				local _, childFrozen = deepFreezeValue(childVal, seenFrozen)
				if not childFrozen then
					allFrozen = false
				end
			end
		end

		if not table.isfrozen(tbl) then
			local okFreeze = pcall(table.freeze, tbl)
			if not okFreeze then
				allFrozen = false
			end
		end

		if not table.isfrozen(tbl) then
			allFrozen = false
		end

		return value, allFrozen
	end

	local function buildInstanceDescriptor(inst: Instance): { [string]: SnapshotValue }
		local descriptor: { [string]: SnapshotValue } = {}

		local okClass, className = pcall(function()
			return inst.ClassName
		end)
		descriptor.className = if okClass and type(className) == "string" then className else "Instance"

		local okPath, fullName = pcall(function()
			return inst:GetFullName()
		end)
		if okPath and type(fullName) == "string" then
			descriptor.path = fullName
		end

		return descriptor
	end

	local function omittedResult(flags: { hadSpecial: boolean }): NodeOutcome
		flags.hadSpecial = true
		local marker = VisorConfig.Serialization.UnsupportedValueMarker
		if type(marker) == "string" and #marker > 0 then
			return {
				kind = "VALUE",
				value = marker,
			}
		end
		return {
			kind = "OMITTED",
			value = nil,
		}
	end

	local function serializeNode(
		value: unknown,
		activeAncestors: { [table]: boolean },
		flags: { hadSpecial: boolean }
	): NodeOutcome
		local valType = type(value)

		if value == nil then
			return {
				kind = "NIL",
				value = nil,
			}
		end

		if valType == "string" or valType == "boolean" then
			local primVal: SnapshotValue = value
			return {
				kind = "VALUE",
				value = primVal,
			}
		end

		if valType == "number" then
			local num: number = value
			if num ~= num or math.abs(num) == math.huge then
				return omittedResult(flags)
			end
			local numVal: SnapshotValue = num
			return {
				kind = "VALUE",
				value = numVal,
			}
		end

		if typeof(value) == "Instance" then
			flags.hadSpecial = true
			local serCfg = VisorConfig.Serialization
			if serCfg.StripInstanceReferences and not serCfg.IncludeInstanceMetadata then
				return {
					kind = "OMITTED",
					value = nil,
				}
			end
			local instObj: Instance = value
			return {
				kind = "VALUE",
				value = buildInstanceDescriptor(instObj),
			}
		end

		if valType == "table" then
			local tbl: { [any]: any } = value
			if activeAncestors[tbl] then
				flags.hadSpecial = true
				return {
					kind = "VALUE",
					value = VisorConfig.Serialization.CyclicTableMarker,
				}
			end

			activeAncestors[tbl] = true

			local hasStringKey = false
			local hasNonArrayNumberKey = false
			local hasOtherNonStringKey = false
			local maxPositiveInt = 0
			local positiveIntCount = 0
			local existingPositiveIntKeys: { number } = {}

			local currentKey: unknown = nil
			while true do
				local okNext, k = safeNext(tbl, currentKey)
				if not okNext then
					flags.hadSpecial = true
					break
				end
				if k == nil then
					break
				end
				currentKey = k

				if type(k) == "string" then
					hasStringKey = true
				elseif type(k) == "number" then
					local numKey: number = k
					if numKey >= 1 and math.floor(numKey) == numKey and math.abs(numKey) ~= math.huge then
						positiveIntCount += 1
						table.insert(existingPositiveIntKeys, numKey)
						if numKey > maxPositiveInt then
							maxPositiveInt = numKey
						end
					else
						hasNonArrayNumberKey = true
					end
				else
					hasOtherNonStringKey = true
				end
			end

			local isDenseArray = (not hasStringKey)
				and (not hasNonArrayNumberKey)
				and (not hasOtherNonStringKey)
				and (positiveIntCount > 0)
				and (maxPositiveInt == positiveIntCount)

			local result: SnapshotValue

			if isDenseArray then
				local arr: { SnapshotValue } = {}
				for i = 1, maxPositiveInt do
					local okRaw, rawItem = safeRawGet(tbl, i)
					if okRaw then
						local itemOutcome = serializeNode(rawItem, activeAncestors, flags)
						if itemOutcome.kind == "VALUE" and itemOutcome.value ~= nil then
							arr[i] = itemOutcome.value
						end
					else
						flags.hadSpecial = true
					end
				end
				result = arr
			elseif positiveIntCount > 0 and not hasStringKey and not hasNonArrayNumberKey and not hasOtherNonStringKey then
				local sparseDict: { [string]: SnapshotValue } = {}
				flags.hadSpecial = true
				for _, numKey in ipairs(existingPositiveIntKeys) do
					local strKey = tostring(numKey)
					if sparseDict[strKey] ~= nil then
						continue
					end

					local okRaw, rawItem = safeRawGet(tbl, numKey)
					if okRaw and rawItem ~= nil then
						local itemOutcome = serializeNode(rawItem, activeAncestors, flags)
						if itemOutcome.kind == "VALUE" and itemOutcome.value ~= nil then
							sparseDict[strKey] = itemOutcome.value
						end
					elseif not okRaw then
						flags.hadSpecial = true
					end
				end
				result = sparseDict
			else
				local dict: { [string]: SnapshotValue } = {}
				local numericKeysToProcess: { number } = {}

				local iterKey: unknown = nil
				while true do
					local okNext, k = safeNext(tbl, iterKey)
					if not okNext then
						flags.hadSpecial = true
						break
					end
					if k == nil then
						break
					end
					iterKey = k

					if type(k) == "string" then
						local strKey: string = k
						local okRaw, rawVal = safeRawGet(tbl, strKey)
						if okRaw then
							local valOutcome = serializeNode(rawVal, activeAncestors, flags)
							if valOutcome.kind == "VALUE" and valOutcome.value ~= nil then
								dict[strKey] = valOutcome.value
							end
						else
							flags.hadSpecial = true
						end
					elseif type(k) == "number" then
						local numKey: number = k
						if numKey >= 1 and math.floor(numKey) == numKey and math.abs(numKey) ~= math.huge then
							table.insert(numericKeysToProcess, numKey)
						else
							flags.hadSpecial = true
						end
					else
						flags.hadSpecial = true
					end
				end

				for _, numKey in ipairs(numericKeysToProcess) do
					flags.hadSpecial = true
					local strKey = tostring(numKey)
					if dict[strKey] ~= nil then
						continue
					end

					local okRaw, rawVal = safeRawGet(tbl, numKey)
					if okRaw and rawVal ~= nil then
						local valOutcome = serializeNode(rawVal, activeAncestors, flags)
						if valOutcome.kind == "VALUE" and valOutcome.value ~= nil then
							dict[strKey] = valOutcome.value
						end
					elseif not okRaw then
						flags.hadSpecial = true
					end
				end

				result = dict
			end

			activeAncestors[tbl] = nil
			return {
				kind = "VALUE",
				value = result,
			}
		end

		return omittedResult(flags)
	end

	local function resolveRootOutcome(outcome: NodeOutcome, flags: { hadSpecial: boolean }): SnapshotValue
		if outcome.kind == "NIL" then
			return nil
		end

		if outcome.kind == "OMITTED" then
			flags.hadSpecial = true
			local marker = VisorConfig.Serialization.UnsupportedValueMarker
			if type(marker) == "string" and #marker > 0 then
				return marker
			end
			return nil
		end

		return outcome.value
	end

	function SnapshotSerializer.Serialize(value: unknown): SnapshotRecord
		local flags = { hadSpecial = false }
		local outcome = serializeNode(value, {}, flags)
		local rootData = resolveRootOutcome(outcome, flags)

		local shouldFreeze = VisorConfig.Serialization.RecursiveFreeze
		local finalData: SnapshotValue = rootData
		local allTablesFrozen = true

		if type(finalData) == "table" then
			if shouldFreeze then
				local frozenVal, frozenOk = deepFreezeValue(finalData, {})
				finalData = frozenVal
				allTablesFrozen = frozenOk
			else
				allTablesFrozen = table.isfrozen(finalData)
			end
		end

		return {
			data = finalData,
			isFrozen = if type(finalData) == "table" then allTablesFrozen else false,
			hadInstanceOrUnsupported = flags.hadSpecial,
		}
	end

	return SnapshotSerializer
end

--
-- CORE MODULES
--

MODULE_LOADERS["SessionRunCounter"] = function(req: (name: string) -> any): any
	local VisorConfig = req("VisorConfig")
	local _ = req("VisorTypes")

	local SessionRunCounter = {}

	local runCount: number = 0
	local hasRecordedInitialStartup: boolean = false

	local function normalizeCount(value: unknown): number
		if type(value) == "number" and value == value and math.abs(value) ~= math.huge then
			return math.max(0, math.floor(value))
		end
		return 0
	end

	function SessionRunCounter.RecordExecutionStart(_self: any?): number
		local _ = VisorConfig.Lifecycle.DefaultScope

		if not hasRecordedInitialStartup then
			hasRecordedInitialStartup = true
			runCount = normalizeCount(runCount) + 1
		end

		return runCount
	end

	function SessionRunCounter.GetRunCount(_self: any?): number
		runCount = normalizeCount(runCount)
		return runCount
	end

	function SessionRunCounter.IsFirstRun(_self: any?): boolean
		return SessionRunCounter.GetRunCount() == 1
	end

	local _contractCheck: SessionRunCounterContract = SessionRunCounter
	local _ = _contractCheck

	return SessionRunCounter
end

MODULE_LOADERS["LifecycleManager"] = function(req: (name: string) -> any): any
	local _ = req("VisorTypes")

	local LifecycleManager = {}

	local ALLOWED_SCOPES: { [string]: boolean } = {
		Default = true,
		Bootstrap = true,
		Character = true,
		Camera = true,
		Visor = true,
	}

	local scopeBuckets: { [string]: ScopeBucket } = {}
	local preservedRegistry: { [string]: unknown } = {}

	local function createEmptyBucket(): ScopeBucket
		return {
			connections = {},
			threads = {},
			tweens = {},
			instances = {},
		}
	end

	local function normalizeScope(scope: LifecycleScope?): string
		if type(scope) == "string" and ALLOWED_SCOPES[scope] then
			return scope
		end
		return "Default"
	end

	local function getOrCreateBucket(scopeName: string): ScopeBucket
		local bucket = scopeBuckets[scopeName]
		if not bucket then
			bucket = createEmptyBucket()
			scopeBuckets[scopeName] = bucket
		end
		return bucket
	end

	local function removeFromAllBuckets(kind: "connection" | "thread" | "tween" | "instance", item: any): ()
		for _, bucket in pairs(scopeBuckets) do
			if kind == "connection" then
				local connKey: RBXScriptConnection = item
				bucket.connections[connKey] = nil
			elseif kind == "thread" then
				local threadKey: thread = item
				bucket.threads[threadKey] = nil
			elseif kind == "tween" then
				local tweenKey: Tween = item
				bucket.tweens[tweenKey] = nil
			elseif kind == "instance" then
				local instKey: Instance = item
				bucket.instances[instKey] = nil
			end
		end
	end

	local function disconnectSafely(conn: RBXScriptConnection): ()
		local okConnected, isConnected = pcall(function()
			return conn.Connected
		end)
		if okConnected and isConnected == false then
			return
		end
		pcall(function()
			conn:Disconnect()
		end)
	end

	local function cancelThreadSafely(co: thread): ()
		local okStatus, status = pcall(coroutine.status, co)
		if not okStatus or status == "dead" then
			return
		end
		if coroutine.running() == co then
			return
		end
		if status == "suspended" or status == "normal" then
			pcall(task.cancel, co)
		end
	end

	local function cleanupTweenSafely(tween: Tween): ()
		pcall(function()
			tween:Cancel()
		end)
		pcall(function()
			tween:Destroy()
		end)
	end

	local function cleanupInstanceSafely(inst: Instance): ()
		pcall(function()
			inst:Destroy()
		end)
	end

	local function flushBucket(bucket: ScopeBucket): ()
		for conn in pairs(bucket.connections) do
			bucket.connections[conn] = nil
			disconnectSafely(conn)
		end

		for co in pairs(bucket.threads) do
			bucket.threads[co] = nil
			cancelThreadSafely(co)
		end

		for tween in pairs(bucket.tweens) do
			bucket.tweens[tween] = nil
			cleanupTweenSafely(tween)
		end

		for inst in pairs(bucket.instances) do
			bucket.instances[inst] = nil
			cleanupInstanceSafely(inst)
		end
	end

	function LifecycleManager.TrackConnection(
		_selfOrConn: any,
		connOrScope: RBXScriptConnection | LifecycleScope?,
		maybeScope: LifecycleScope?
	): RBXScriptConnection
		local conn: RBXScriptConnection
		local scopeArg: LifecycleScope?

		if typeof(_selfOrConn) == "RBXScriptConnection" then
			conn = _selfOrConn
			scopeArg = connOrScope
		else
			conn = connOrScope
			scopeArg = maybeScope
		end

		if typeof(conn) ~= "RBXScriptConnection" then
			error("LifecycleManager.TrackConnection expected an RBXScriptConnection", 2)
		end

		removeFromAllBuckets("connection", conn)
		local bucket = getOrCreateBucket(normalizeScope(scopeArg))
		bucket.connections[conn] = true
		return conn
	end

	function LifecycleManager.TrackThread(
		_selfOrThread: any,
		threadOrScope: thread | LifecycleScope?,
		maybeScope: LifecycleScope?
	): thread
		local co: thread
		local scopeArg: LifecycleScope?

		if type(_selfOrThread) == "thread" then
			co = _selfOrThread
			scopeArg = threadOrScope
		else
			co = threadOrScope
			scopeArg = maybeScope
		end

		if type(co) ~= "thread" then
			error("LifecycleManager.TrackThread expected a thread", 2)
		end

		removeFromAllBuckets("thread", co)
		local bucket = getOrCreateBucket(normalizeScope(scopeArg))
		bucket.threads[co] = true
		return co
	end

	function LifecycleManager.TrackTween(
		_selfOrTween: any,
		tweenOrScope: Tween | LifecycleScope?,
		maybeScope: LifecycleScope?
	): Tween
		local tween: Tween
		local scopeArg: LifecycleScope?

		if typeof(_selfOrTween) == "Instance" and _selfOrTween:IsA("Tween") then
			tween = _selfOrTween
			scopeArg = tweenOrScope
		else
			tween = tweenOrScope
			scopeArg = maybeScope
		end

		if typeof(tween) ~= "Instance" or not tween:IsA("Tween") then
			error("LifecycleManager.TrackTween expected a Tween", 2)
		end

		removeFromAllBuckets("tween", tween)
		local bucket = getOrCreateBucket(normalizeScope(scopeArg))
		bucket.tweens[tween] = true
		return tween
	end

	function LifecycleManager.TrackInstance(
		_selfOrInst: any,
		instOrScope: Instance | LifecycleScope?,
		maybeScope: LifecycleScope?
	): Instance
		local inst: Instance
		local scopeArg: LifecycleScope?

		if typeof(_selfOrInst) == "Instance" then
			inst = _selfOrInst
			scopeArg = instOrScope
		else
			inst = instOrScope
			scopeArg = maybeScope
		end

		if typeof(inst) ~= "Instance" then
			error("LifecycleManager.TrackInstance expected an Instance", 2)
		end

		removeFromAllBuckets("instance", inst)
		local bucket = getOrCreateBucket(normalizeScope(scopeArg))
		bucket.instances[inst] = true
		return inst
	end

	function LifecycleManager.RegisterPreserved(_selfOrName: any, nameOrRef: any, maybeRef: unknown): ()
		local name: string
		local moduleRef: unknown

		if type(_selfOrName) == "string" then
			name = _selfOrName
			moduleRef = nameOrRef
		else
			name = nameOrRef
			moduleRef = maybeRef
		end

		if type(name) ~= "string" or #name == 0 then
			return
		end

		preservedRegistry[name] = moduleRef
	end

	function LifecycleManager.GetPreserved(_selfOrName: any, maybeName: any): unknown
		local name = if type(_selfOrName) == "string" then _selfOrName else maybeName
		if type(name) ~= "string" or #name == 0 then
			return nil
		end
		return preservedRegistry[name]
	end

	function LifecycleManager.CleanupScope(_selfOrScope: any, maybeScope: any): ()
		local rawScope = if type(_selfOrScope) == "string" then _selfOrScope else maybeScope
		local scopeName = normalizeScope(rawScope)
		local bucket = scopeBuckets[scopeName]
		if not bucket then
			return
		end
		scopeBuckets[scopeName] = nil
		flushBucket(bucket)
	end

	function LifecycleManager.CleanupAll(_selfOrPreserve: any, maybePreserve: any): ()
		local preserveFlag: boolean
		if type(_selfOrPreserve) == "boolean" then
			preserveFlag = _selfOrPreserve
		elseif type(maybePreserve) == "boolean" then
			preserveFlag = maybePreserve
		else
			preserveFlag = false
		end

		for scopeName, bucket in pairs(scopeBuckets) do
			scopeBuckets[scopeName] = nil
			flushBucket(bucket)
		end

		if not preserveFlag then
			for key in pairs(preservedRegistry) do
				preservedRegistry[key] = nil
			end
		end
	end

	local _contractCheck: LifecycleResourceTracker & PreservedModuleRegistry = LifecycleManager
	local _ = _contractCheck

	return LifecycleManager
end

MODULE_LOADERS["CameraModeDetector"] = function(req: (name: string) -> any): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local Workspace = game:GetService("Workspace")

	local VisorConfig = req("VisorConfig")
	local _ = req("VisorTypes")
	local LifecycleManager = req("LifecycleManager")

	local SCOPE_NAME: LifecycleScope = VisorConfig.Lifecycle.CameraScope

	local CameraModeDetector = {}

	local isRunning: boolean = false
	local currentState: CameraState = "THIRD_PERSON"
	local subscribers: { [number]: StateChangedCallback } = {}
	local nextSubscriberId: number = 0
	local ownedConnections: { RBXScriptConnection } = {}

	local isSuspended: boolean = false
	local pendingTargetState: CameraState? = nil
	local pendingSinceClock: number = 0
	local lastTransitionClock: number = -math.huge
	local currentAnchorPos: Vector3? = nil

	local function nowClock(): number
		return os.clock()
	end

	local function emitStateChanged(newState: CameraState, prevState: CameraState): ()
		local snapshot: { StateChangedCallback } = {}
		for _, callback in pairs(subscribers) do
			table.insert(snapshot, callback)
		end

		for _, callback in ipairs(snapshot) do
			pcall(callback, newState, prevState)
		end
	end

	local function commitState(nextState: CameraState, atClock: number): ()
		if nextState == currentState then
			return
		end

		local prevState = currentState
		currentState = nextState
		lastTransitionClock = atClock
		pendingTargetState = nil
		pendingSinceClock = 0

		emitStateChanged(nextState, prevState)
	end

	local function clearPendingTransition(): ()
		pendingTargetState = nil
		pendingSinceClock = 0
	end

	local function trackOwnedConnection(conn: RBXScriptConnection): RBXScriptConnection
		table.insert(ownedConnections, conn)
		LifecycleManager.TrackConnection(conn, SCOPE_NAME)
		return conn
	end

	local function disconnectOwnedConnections(): ()
		for i = #ownedConnections, 1, -1 do
			local conn = ownedConnections[i]
			ownedConnections[i] = nil
			if conn then
				local okConnected, connected = pcall(function()
					return conn.Connected
				end)
				if not okConnected or connected then
					pcall(function()
						conn:Disconnect()
					end)
				end
			end
		end
	end

	local function getActiveCamera(): Camera?
		local okCam, cam = pcall(function()
			return Workspace.CurrentCamera
		end)
		if okCam and typeof(cam) == "Instance" and cam:IsA("Camera") then
			return cam
		end
		return nil
	end

	local function getCharacterAnchorPosition(player: Player?): Vector3?
		local activePlayer = player or Players.LocalPlayer
		if not activePlayer then
			return nil
		end

		local character = activePlayer.Character
		if not character or character.Parent == nil then
			return nil
		end

		local head = character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head.Position
		end

		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root.Position
		end

		local okPivot, pivot = pcall(function()
			return character:GetPivot()
		end)
		if okPivot and typeof(pivot) == "CFrame" then
			return pivot.Position
		end

		return nil
	end

	local function isCameraSuspended(cam: Camera?, anchorPos: Vector3?): boolean
		local camCfg = VisorConfig.Camera

		if isSuspended then
			return true
		end

		if cam == nil then
			if camCfg.SuspendOnMissingCamera then
				return true
			end
		else
			local okType, camType = pcall(function()
				return cam.CameraType
			end)
			if okType and camCfg.SuspendOnScriptableCamera and camType == Enum.CameraType.Scriptable then
				return true
			end
		end

		if anchorPos == nil and camCfg.SuspendOnMissingCharacter then
			return true
		end

		return false
	end

	local function measureZoomDistance(cam: Camera, anchorPos: Vector3): number?
		local okCamCf, camCf = pcall(function()
			return cam.CFrame
		end)
		if not okCamCf or typeof(camCf) ~= "CFrame" then
			return nil
		end

		local okFocus, focusCf = pcall(function()
			return cam.Focus
		end)

		local referencePos = anchorPos
		if okFocus and typeof(focusCf) == "CFrame" then
			referencePos = anchorPos:Lerp(focusCf.Position, 0.35)
		end

		return (camCf.Position - referencePos).Magnitude
	end

	local function computeInitialState(
		cam: Camera?,
		anchorPos: Vector3?,
		previousState: CameraState
	): CameraState
		if isCameraSuspended(cam, anchorPos) or cam == nil or anchorPos == nil then
			return "THIRD_PERSON"
		end

		local distance = measureZoomDistance(cam, anchorPos)
		if distance == nil then
			return "THIRD_PERSON"
		end

		local camCfg = VisorConfig.Camera
		local enterDist = camCfg.FirstPersonEnterDistance
		local exitDist = math.max(camCfg.FirstPersonExitDistance, enterDist + 0.05)

		if distance <= enterDist then
			return "FIRST_PERSON_ACTIVE"
		end

		if distance >= exitDist then
			return "THIRD_PERSON"
		end

		if previousState == "FIRST_PERSON_ACTIVE" or previousState == "ENTERING_FIRST_PERSON" then
			return "FIRST_PERSON_ACTIVE"
		end

		return "THIRD_PERSON"
	end

	local function evaluateDesiredState(distance: number?): CameraState?
		if distance == nil then
			return nil
		end

		local camCfg = VisorConfig.Camera
		local enterDist = camCfg.FirstPersonEnterDistance
		local exitDist = math.max(camCfg.FirstPersonExitDistance, enterDist + 0.05)

		if currentState == "THIRD_PERSON" or currentState == "LEAVING_FIRST_PERSON" then
			if distance <= enterDist then
				return "ENTERING_FIRST_PERSON"
			end
			if currentState == "LEAVING_FIRST_PERSON" and distance >= exitDist then
				return "THIRD_PERSON"
			end
			return currentState
		end

		if distance >= exitDist then
			return "LEAVING_FIRST_PERSON"
		end
		if currentState == "ENTERING_FIRST_PERSON" and distance <= enterDist then
			return "FIRST_PERSON_ACTIVE"
		end
		return currentState
	end

	local function stepDetection(): ()
		if not isRunning then
			return
		end

		local t = nowClock()
		local camCfg = VisorConfig.Camera

		local cam = getActiveCamera()
		local anchorPos = getCharacterAnchorPosition(Players.LocalPlayer)

		if isCameraSuspended(cam, anchorPos) then
			currentAnchorPos = anchorPos
			clearPendingTransition()
			if currentState ~= "THIRD_PERSON" then
				commitState("THIRD_PERSON", t)
			end
			return
		end

		local hadLargeDisplacement = false
		if anchorPos ~= nil and currentAnchorPos ~= nil then
			if (anchorPos - currentAnchorPos).Magnitude > 25 then
				hadLargeDisplacement = true
			end
		end
		currentAnchorPos = anchorPos

		if hadLargeDisplacement then
			clearPendingTransition()
			return
		end

		if cam == nil or anchorPos == nil then
			clearPendingTransition()
			if currentState ~= "THIRD_PERSON" then
				commitState("THIRD_PERSON", t)
			end
			return
		end

		local distance = measureZoomDistance(cam, anchorPos)
		local desiredState = evaluateDesiredState(distance)
		if desiredState == nil or desiredState == currentState then
			clearPendingTransition()
			return
		end

		if pendingTargetState ~= desiredState then
			pendingTargetState = desiredState
			pendingSinceClock = t
			return
		end

		local requiredHold = if desiredState == "FIRST_PERSON_ACTIVE" or desiredState == "THIRD_PERSON"
			then camCfg.HysteresisHoldSeconds
			else camCfg.TransitionDebounceSeconds

		if (t - lastTransitionClock) < camCfg.TransitionDebounceSeconds then
			return
		end

		if (t - pendingSinceClock) >= requiredHold then
			commitState(desiredState, t)
		end
	end

	local function bindLifecycle(): ()
		disconnectOwnedConnections()

		local heartbeatConn = RunService.Heartbeat:Connect(function()
			stepDetection()
		end)
		trackOwnedConnection(heartbeatConn)

		local cameraChangedConn = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			clearPendingTransition()
		end)
		trackOwnedConnection(cameraChangedConn)

		local player = Players.LocalPlayer
		if player then
			local charAddedConn = player.CharacterAdded:Connect(function()
				clearPendingTransition()
				currentAnchorPos = nil
			end)
			trackOwnedConnection(charAddedConn)

			local charRemovingConn = player.CharacterRemoving:Connect(function()
				clearPendingTransition()
				currentAnchorPos = nil
			end)
			trackOwnedConnection(charRemovingConn)
		end
	end

	function CameraModeDetector.Start(_self: any?): ()
		if isRunning then
			return
		end

		local cam = getActiveCamera()
		local anchorPos = getCharacterAnchorPosition(Players.LocalPlayer)

		isRunning = true
		clearPendingTransition()
		currentAnchorPos = anchorPos
		currentState = computeInitialState(cam, anchorPos, currentState)
		bindLifecycle()
	end

	function CameraModeDetector.Stop(_self: any?): ()
		if not isRunning and #ownedConnections == 0 then
			clearPendingTransition()
			return
		end

		isRunning = false
		clearPendingTransition()
		disconnectOwnedConnections()
	end

	function CameraModeDetector.SetSuspended(_selfOrFlag: any, maybeFlag: any): ()
		local flag = if type(_selfOrFlag) == "boolean" then _selfOrFlag else maybeFlag
		if type(flag) == "boolean" then
			isSuspended = flag
			if isSuspended then
				clearPendingTransition()
				if isRunning and currentState ~= "THIRD_PERSON" then
					commitState("THIRD_PERSON", nowClock())
				elseif not isRunning then
					currentState = "THIRD_PERSON"
				end
			end
		end
	end

	function CameraModeDetector.GetCameraState(_self: any?): CameraState
		return currentState
	end

	function CameraModeDetector.IsFirstPerson(_self: any?): boolean
		return currentState == "ENTERING_FIRST_PERSON" or currentState == "FIRST_PERSON_ACTIVE"
	end

	function CameraModeDetector.OnStateChanged(_selfOrCb: any, maybeCb: any): DisconnectFn
		local callback: StateChangedCallback = if type(_selfOrCb) == "function"
			then _selfOrCb
			else maybeCb

		if type(callback) ~= "function" then
			return function() end
		end

		nextSubscriberId += 1
		local id = nextSubscriberId
		subscribers[id] = callback

		local active = true
		return function()
			if not active then
				return
			end
			active = false
			subscribers[id] = nil
		end
	end

	local _contractCheck: CameraModeDetectorContract = CameraModeDetector
	local _ = _contractCheck

	return CameraModeDetector
end

MODULE_LOADERS["CameraPresentationController"] = function(req: (name: string) -> any): any
	local VisorConfig = req("VisorConfig")
	local _ = req("VisorTypes")
	local LifecycleManager = req("LifecycleManager")
	local CameraModeDetector = req("CameraModeDetector")

	local PRESENTATION_SCOPE: LifecycleScope = VisorConfig.Lifecycle.CameraScope

	local CameraPresentationController = {}

	local isRunning: boolean = false
	local currentState: CameraState = "THIRD_PERSON"
	local entryPresentationActive: boolean = false
	local unsubscribeDetector: DisconnectFn? = nil
	local ownedConnections: { RBXScriptConnection } = {}
	local presentationSubscribers: { [number]: PresentationChangedCallback } = {}
	local nextSubscriberId: number = 0

	local function trackOwnedConnection(conn: RBXScriptConnection): RBXScriptConnection
		table.insert(ownedConnections, conn)
		LifecycleManager.TrackConnection(conn, PRESENTATION_SCOPE)
		return conn
	end

	local function releaseOwnedConnections(): ()
		for i = #ownedConnections, 1, -1 do
			local conn = ownedConnections[i]
			ownedConnections[i] = nil
			if conn and conn.Connected then
				pcall(function()
					conn:Disconnect()
				end)
			end
		end
	end

	local function emitPresentationChanged(active: boolean): ()
		local snapshot: { PresentationChangedCallback } = {}
		for _, callback in pairs(presentationSubscribers) do
			table.insert(snapshot, callback)
		end

		for _, callback in ipairs(snapshot) do
			pcall(callback, active)
		end
	end

	local function setPresentationActive(nextActive: boolean): ()
		if entryPresentationActive == nextActive then
			return
		end
		entryPresentationActive = nextActive
		emitPresentationChanged(entryPresentationActive)
	end

	local function clearPresentationSubscribers(): ()
		for id in pairs(presentationSubscribers) do
			presentationSubscribers[id] = nil
		end
	end

	local function coordinateEnterPresentation(): ()
		setPresentationActive(true)
	end

	local function coordinateExitPresentation(): ()
		setPresentationActive(false)
	end

	local function handleCameraStateTransition(newState: CameraState, _prevState: CameraState): ()
		if not isRunning then
			return
		end

		currentState = newState

		if newState == "ENTERING_FIRST_PERSON" then
			coordinateEnterPresentation()
		elseif newState == "FIRST_PERSON_ACTIVE" then
			setPresentationActive(true)
		elseif newState == "LEAVING_FIRST_PERSON" then
			coordinateExitPresentation()
		elseif newState == "THIRD_PERSON" then
			setPresentationActive(false)
		end
	end

	function CameraPresentationController.OnPresentationChanged(
		_selfOrCb: any,
		maybeCb: any
	): DisconnectFn
		local callback: PresentationChangedCallback = if type(_selfOrCb) == "function"
			then _selfOrCb
			else maybeCb

		if type(callback) ~= "function" then
			return function() end
		end

		nextSubscriberId += 1
		local id = nextSubscriberId
		presentationSubscribers[id] = callback

		local active = true
		return function()
			if not active then
				return
			end
			active = false
			presentationSubscribers[id] = nil
		end
	end

	function CameraPresentationController.Start(_self: any?): ()
		if isRunning then
			return
		end

		isRunning = true
		entryPresentationActive = false
		currentState = CameraModeDetector.GetCameraState()
		local initialActive = (currentState == "ENTERING_FIRST_PERSON" or currentState == "FIRST_PERSON_ACTIVE")

		if unsubscribeDetector then
			pcall(unsubscribeDetector)
			unsubscribeDetector = nil
		end

		unsubscribeDetector = CameraModeDetector.OnStateChanged(
			function(newState: CameraState, prevState: CameraState)
				handleCameraStateTransition(newState, prevState)
			end
		)

		setPresentationActive(initialActive)
	end

	function CameraPresentationController.Stop(_self: any?): ()
		local hadActivePresentation = entryPresentationActive

		if not isRunning and unsubscribeDetector == nil and #ownedConnections == 0 then
			clearPresentationSubscribers()
			entryPresentationActive = false
			return
		end

		isRunning = false

		if unsubscribeDetector then
			local unsub = unsubscribeDetector
			unsubscribeDetector = nil
			pcall(unsub)
		end

		releaseOwnedConnections()
		entryPresentationActive = false
		currentState = CameraModeDetector.GetCameraState()

		if hadActivePresentation then
			emitPresentationChanged(false)
		end

		clearPresentationSubscribers()
	end

	function CameraPresentationController.GetState(_self: any?): CameraState
		return currentState
	end

	local _ = trackOwnedConnection
	local _contractCheck: CameraPresentationControllerContract = CameraPresentationController
	local _ = _contractCheck

	return CameraPresentationController
end

MODULE_LOADERS["VisorShell"] = function(req: (name: string) -> any): any
	local Players = game:GetService("Players")

	local VisorConfig = req("VisorConfig")
	local _ = req("VisorTypes")
	local LifecycleManager = req("LifecycleManager")

	local VISOR_SCOPE: LifecycleScope = VisorConfig.Lifecycle.VisorScope

	local VALID_MODES: { [string]: ScanModeName } = {
		BIO_SCAN = "BIO_SCAN",
		OBJECT_SCAN = "OBJECT_SCAN",
		ENV_SCAN = "ENV_SCAN",
	}

	local function resolveDefaultMode(): ScanModeName
		local shellCfg = VisorConfig.Shell
		if type(shellCfg) == "table" then
			local configured = VALID_MODES[shellCfg.DefaultModeName]
			if configured then
				return configured
			end
		end
		return "BIO_SCAN"
	end

	local VisorShell = {}

	local screenGui: ScreenGui? = nil
	local mainFrame: Frame? = nil
	local currentMode: ScanModeName = resolveDefaultMode()
	local isMounted: boolean = false

	local function getPlayerGui(): PlayerGui?
		local localPlayer = Players.LocalPlayer
		if not localPlayer then
			return nil
		end

		local gui = localPlayer:FindFirstChildOfClass("PlayerGui")
		if not gui then
			local okWait, waitedGui = pcall(function()
				return localPlayer:WaitForChild("PlayerGui", 5)
			end)
			if okWait and typeof(waitedGui) == "Instance" and waitedGui:IsA("PlayerGui") then
				gui = waitedGui
			end
		end

		return gui
	end

	local function normalizeMode(modeName: unknown): ScanModeName?
		if type(modeName) == "string" then
			return VALID_MODES[modeName]
		end
		return nil
	end

	local function resolveStartVisible(): boolean
		local shellCfg = VisorConfig.Shell
		if type(shellCfg) == "table" and type(shellCfg.StartVisible) == "boolean" then
			return shellCfg.StartVisible
		end
		return false
	end

	local function createMinimalShellHierarchy(parentGui: PlayerGui, startVisible: boolean): (ScreenGui, Frame)
		local gui = Instance.new("ScreenGui")
		gui.Name = "VisorSystemShellGui"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.Enabled = startVisible
		gui.Parent = parentGui

		local frame = Instance.new("Frame")
		frame.Name = "VisorMainFrame"
		frame.Size = UDim2.fromScale(1, 1)
		frame.Position = UDim2.fromScale(0, 0)
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.Visible = startVisible
		frame:SetAttribute("ActiveScanMode", currentMode)
		frame.Parent = gui

		return gui, frame
	end

	function VisorShell.Mount(_self: any?): boolean
		if isMounted and screenGui ~= nil and mainFrame ~= nil then
			return true
		end

		local playerGui = getPlayerGui()
		if not playerGui then
			return false
		end

		local startVisible = resolveStartVisible()
		local gui, frame = createMinimalShellHierarchy(playerGui, startVisible)

		screenGui = gui
		mainFrame = frame
		isMounted = true

		LifecycleManager.TrackInstance(gui, VISOR_SCOPE)

		return true
	end

	function VisorShell.SetFrameVisible(_selfOrVisible: any, maybeVisible: any): ()
		local visibleArg = if type(_selfOrVisible) == "boolean" then _selfOrVisible else maybeVisible
		if type(visibleArg) ~= "boolean" then
			return
		end

		if not isMounted or screenGui == nil or mainFrame == nil then
			return
		end

		screenGui.Enabled = visibleArg
		mainFrame.Visible = visibleArg
	end

	function VisorShell.SetMode(_selfOrMode: any, maybeMode: any): boolean
		local rawMode = if type(_selfOrMode) == "string" then _selfOrMode else maybeMode
		local resolvedMode = normalizeMode(rawMode)
		if not resolvedMode then
			return false
		end

		currentMode = resolvedMode
		local targetFrame = mainFrame
		if targetFrame ~= nil then
			pcall(function()
				targetFrame:SetAttribute("ActiveScanMode", currentMode)
			end)
		end

		return true
	end

	function VisorShell.GetMode(_self: any?): ScanModeName
		return currentMode
	end

	function VisorShell.Destroy(_self: any?): ()
		local guiToDestroy = screenGui
		local frameToDestroy = mainFrame

		screenGui = nil
		mainFrame = nil
		isMounted = false

		if frameToDestroy ~= nil then
			pcall(function()
				frameToDestroy:Destroy()
			end)
		end

		if guiToDestroy ~= nil then
			pcall(function()
				guiToDestroy:Destroy()
			end)
		end
	end

	return VisorShell
end

MODULE_LOADERS["VisorActivation"] = function(req: (name: string) -> any): any
	local Players = game:GetService("Players")
	local TweenService = game:GetService("TweenService")

	local VisorConfig = req("VisorConfig")
	local _ = req("VisorTypes")
	local LifecycleManager = req("LifecycleManager")

	local VISOR_SCOPE: LifecycleScope = VisorConfig.Lifecycle.VisorScope
	local ENTER_DURATION_SECONDS: number = 0.5
	local EXIT_DURATION_SECONDS: number = 0.2
	local PALE_BLUE_COLOR: Color3 = Color3.fromRGB(145, 210, 255)
	local PEAK_OVERLAY_TRANSPARENCY: number = 0.55
	local ACTIVATION_DISPLAY_ORDER: number = 25

	local VisorActivation = {}

	local activationGui: ScreenGui? = nil
	local overlayFrame: Frame? = nil
	local activeTween: Tween? = nil
	local sequenceThread: thread? = nil
	local isEntered: boolean = false
	local isDestroyed: boolean = false
	local sequenceGeneration: number = 0

	local function cancelActiveTween(): ()
		local tween = activeTween
		activeTween = nil
		if tween ~= nil then
			pcall(function()
				tween:Cancel()
			end)
			pcall(function()
				tween:Destroy()
			end)
		end
	end

	local function cancelSequenceThread(): ()
		sequenceGeneration += 1
		local co = sequenceThread
		sequenceThread = nil
		if co ~= nil and type(co) == "thread" then
			local okStatus, status = pcall(coroutine.status, co)
			if okStatus and status ~= "dead" and coroutine.running() ~= co then
				pcall(task.cancel, co)
			end
		end
	end

	local function getPlayerGui(): PlayerGui?
		local localPlayer = Players.LocalPlayer
		if not localPlayer then
			return nil
		end

		local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
		if not playerGui then
			local okWait, waitedGui = pcall(function()
				return localPlayer:WaitForChild("PlayerGui", 5)
			end)
			if okWait and typeof(waitedGui) == "Instance" and waitedGui:IsA("PlayerGui") then
				playerGui = waitedGui
			end
		end

		return playerGui
	end

	local function isGuiUsableForPlayer(gui: ScreenGui?, playerGui: PlayerGui): boolean
		if gui == nil then
			return false
		end

		local okCheck, usable = pcall(function()
			if typeof(gui) ~= "Instance" or not gui:IsA("ScreenGui") then
				return false
			end
			if gui.Parent ~= playerGui then
				return false
			end
			if not gui:IsDescendantOf(playerGui) then
				return false
			end
			local _ = gui.Enabled
			return true
		end)

		return okCheck and usable == true
	end

	local function isFrameUsableInGui(frame: Frame?, gui: ScreenGui): boolean
		if frame == nil then
			return false
		end

		local okCheck, usable = pcall(function()
			if typeof(frame) ~= "Instance" or not frame:IsA("Frame") then
				return false
			end
			if frame.Parent ~= gui then
				return false
			end
			if not frame:IsDescendantOf(gui) then
				return false
			end
			local _ = frame.Visible
			return true
		end)

		return okCheck and usable == true
	end

	local function discardStaleInstance(inst: Instance?): ()
		if inst == nil then
			return
		end
		pcall(function()
			inst:Destroy()
		end)
	end

	local function ensureOverlayFrame(): Frame?
		if isDestroyed then
			return nil
		end

		local playerGui = getPlayerGui()
		if not playerGui then
			return nil
		end

		local gui = activationGui
		if not isGuiUsableForPlayer(gui, playerGui) then
			local staleGui = activationGui
			local staleFrame = overlayFrame
			activationGui = nil
			overlayFrame = nil
			discardStaleInstance(staleFrame)
			discardStaleInstance(staleGui)

			local newGui = Instance.new("ScreenGui")
			newGui.Name = "VisorActivationGui"
			newGui.ResetOnSpawn = false
			newGui.IgnoreGuiInset = true
			newGui.DisplayOrder = ACTIVATION_DISPLAY_ORDER
			newGui.Enabled = true
			newGui.Parent = playerGui
			activationGui = newGui
			LifecycleManager.TrackInstance(newGui, VISOR_SCOPE)
			gui = newGui
		else
			local existingGui = gui
			pcall(function()
				if existingGui then
					existingGui.DisplayOrder = ACTIVATION_DISPLAY_ORDER
					existingGui.Enabled = true
				end
			end)
		end

		local activeGui = activationGui
		local frame = overlayFrame
		if activeGui and not isFrameUsableInGui(frame, activeGui) then
			local staleFrame = overlayFrame
			overlayFrame = nil
			discardStaleInstance(staleFrame)

			local newFrame = Instance.new("Frame")
			newFrame.Name = "VisorActivationPaleBlueOverlay"
			newFrame.Size = UDim2.fromScale(1, 1)
			newFrame.Position = UDim2.fromScale(0, 0)
			newFrame.BackgroundColor3 = PALE_BLUE_COLOR
			newFrame.BackgroundTransparency = 1
			newFrame.BorderSizePixel = 0
			newFrame.Visible = false
			newFrame.ZIndex = 50
			newFrame.Parent = activeGui
			overlayFrame = newFrame
			LifecycleManager.TrackInstance(newFrame, VISOR_SCOPE)
			frame = newFrame
		end

		return overlayFrame
	end

	local function hideOverlayImmediate(): ()
		cancelActiveTween()
		cancelSequenceThread()

		local currentFrame = overlayFrame
		if currentFrame ~= nil then
			pcall(function()
				currentFrame.BackgroundTransparency = 1
				currentFrame.Visible = false
			end)
		end
	end

	local function runEnterFlashSequence(frame: Frame, gen: number): ()
		local fadeInSeconds = ENTER_DURATION_SECONDS * 0.35
		local fadeOutSeconds = math.max(0.05, ENTER_DURATION_SECONDS - fadeInSeconds)

		local fadeInInfo = TweenInfo.new(fadeInSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		local fadeInTween = TweenService:Create(frame, fadeInInfo, {
			BackgroundTransparency = PEAK_OVERLAY_TRANSPARENCY,
		})
		activeTween = fadeInTween
		LifecycleManager.TrackTween(fadeInTween, VISOR_SCOPE)

		local okPlayIn = pcall(function()
			fadeInTween:Play()
		end)
		if okPlayIn then
			fadeInTween.Completed:Wait()
		end

		if isDestroyed or not isEntered or sequenceGeneration ~= gen then
			return
		end

		local fadeOutInfo = TweenInfo.new(fadeOutSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		local fadeOutTween = TweenService:Create(frame, fadeOutInfo, {
			BackgroundTransparency = 1,
		})
		activeTween = fadeOutTween
		LifecycleManager.TrackTween(fadeOutTween, VISOR_SCOPE)

		local okPlayOut = pcall(function()
			fadeOutTween:Play()
		end)
		if okPlayOut then
			fadeOutTween.Completed:Wait()
		end

		if sequenceGeneration == gen then
			sequenceThread = nil
			activeTween = nil
			if not isDestroyed then
				pcall(function()
					frame.BackgroundTransparency = 1
					frame.Visible = false
				end)
			end
		end
	end

	function VisorActivation.PlayEnter(_self: any?): ()
		if isDestroyed then
			return
		end

		if isEntered then
			return
		end

		isEntered = true
		cancelActiveTween()
		cancelSequenceThread()

		local frame = ensureOverlayFrame()
		if not frame then
			isEntered = false
			return
		end

		pcall(function()
			frame.BackgroundColor3 = PALE_BLUE_COLOR
			frame.BackgroundTransparency = 1
			frame.Visible = true
		end)

		local gen = sequenceGeneration
		local co = task.spawn(function()
			runEnterFlashSequence(frame, gen)
		end)
		sequenceThread = co
		LifecycleManager.TrackThread(co, VISOR_SCOPE)
	end

	function VisorActivation.PlayExit(_self: any?): ()
		if isDestroyed then
			return
		end

		isEntered = false
		cancelSequenceThread()
		cancelActiveTween()

		local frame = overlayFrame
		if not frame then
			return
		end

		local okParent, parent = pcall(function()
			return frame.Parent
		end)
		if not okParent or parent == nil then
			pcall(function()
				frame.BackgroundTransparency = 1
				frame.Visible = false
			end)
			return
		end

		local exitInfo = TweenInfo.new(EXIT_DURATION_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		local fadeOutTween = TweenService:Create(frame, exitInfo, {
			BackgroundTransparency = 1,
		})
		activeTween = fadeOutTween
		LifecycleManager.TrackTween(fadeOutTween, VISOR_SCOPE)

		local completedConn: RBXScriptConnection? = nil
		completedConn = fadeOutTween.Completed:Connect(function()
			if completedConn then
				completedConn:Disconnect()
				completedConn = nil
			end
			if activeTween == fadeOutTween then
				activeTween = nil
			end
			if not isEntered and overlayFrame == frame then
				pcall(function()
					frame.BackgroundTransparency = 1
					frame.Visible = false
				end)
			end
		end)
		if completedConn then
			LifecycleManager.TrackConnection(completedConn, VISOR_SCOPE)
		end

		local okPlay = pcall(function()
			fadeOutTween:Play()
		end)
		if not okPlay then
			pcall(function()
				frame.BackgroundTransparency = 1
				frame.Visible = false
			end)
		end
	end

	function VisorActivation.Reset(_self: any?): ()
		isEntered = false
		hideOverlayImmediate()
	end

	function VisorActivation.Destroy(_self: any?): ()
		if isDestroyed and activationGui == nil and overlayFrame == nil and activeTween == nil and sequenceThread == nil then
			return
		end

		isDestroyed = true
		isEntered = false
		hideOverlayImmediate()

		local frame = overlayFrame
		local gui = activationGui
		overlayFrame = nil
		activationGui = nil

		if frame ~= nil then
			pcall(function()
				frame:Destroy()
			end)
		end

		if gui ~= nil then
			pcall(function()
				gui:Destroy()
			end)
		end
	end

	return VisorActivation
end

MODULE_LOADERS["SystemBootstrap"] = function(req: (name: string) -> any): any
	local PRESERVED_RUN_COUNTER_KEY: string = "SessionRunCounter"

	local SystemBootstrap = {}

	local isInitialized: boolean = false
	local isRunning: boolean = false
	local isInitializing: boolean = false
	local isRestarting: boolean = false
	local isShutdown: boolean = false
	local hasRecordedInitialRun: boolean = false
	local hasRegisteredPreservedRunCounter: boolean = false
	local presentationActive: boolean = false

	local generationToken: number = 0
	local unsubscribePresentation: (() -> ())? = nil
	local cachedModules: Stage1Modules? = nil

	local function loadOrderedModules(): Stage1Modules
		return {
			VisorConfig = req("VisorConfig"),
			VisorTypes = req("VisorTypes"),
			ScanIdentity = req("ScanIdentity"),
			SnapshotSerializer = req("SnapshotSerializer"),
			SessionRunCounter = req("SessionRunCounter"),
			LifecycleManager = req("LifecycleManager"),
			CameraModeDetector = req("CameraModeDetector"),
			CameraPresentationController = req("CameraPresentationController"),
			VisorShell = req("VisorShell"),
			VisorActivation = req("VisorActivation"),
		}
	end

	local function disconnectPresentationSubscription(): ()
		local unsub = unsubscribePresentation
		unsubscribePresentation = nil
		if unsub ~= nil then
			pcall(unsub)
		end
	end

	local function isTokenValid(expectedToken: number, allowDuringStartup: boolean): boolean
		if expectedToken ~= generationToken or isShutdown then
			return false
		end
		if isRunning then
			return true
		end
		return allowDuringStartup and isInitializing
	end

	local function expectedTokenMismatchOrShutdown(token: number): boolean
		return token ~= generationToken or isShutdown
	end

	local function canContinuePreservingCleanup(token: number): boolean
		return token == generationToken and not isShutdown
	end

	local function applyPresentationState(
		active: boolean,
		modules: Stage1Modules?,
		expectedToken: number,
		allowDuringStartup: boolean
	): ()
		if not isTokenValid(expectedToken, allowDuringStartup) then
			return
		end
		if not modules then
			return
		end
		if presentationActive == active then
			return
		end

		presentationActive = active

		if active then
			modules.VisorShell.SetFrameVisible(true)
			modules.VisorActivation.PlayEnter()
		else
			modules.VisorActivation.PlayExit()
			modules.VisorShell.SetFrameVisible(false)
		end
	end

	local function ensureInitialShellAndActivationHidden(modules: Stage1Modules): ()
		presentationActive = false

		local mounted = modules.VisorShell.Mount()
		if mounted == false then
			error("SystemBootstrap failed to mount VisorShell", 2)
		end

		modules.VisorShell.SetFrameVisible(false)
		modules.VisorActivation.Reset()
	end

	local function bindPresentationCallback(modules: Stage1Modules, expectedToken: number): ()
		disconnectPresentationSubscription()

		local unsub = modules.CameraPresentationController.OnPresentationChanged(function(active: boolean)
			applyPresentationState(active, modules, expectedToken, true)
		end)

		if type(unsub) == "function" then
			unsubscribePresentation = unsub
		end
	end

	local function registerPreservedRunCounter(modules: Stage1Modules): ()
		hasRegisteredPreservedRunCounter = false
		if type(modules.LifecycleManager.RegisterPreserved) ~= "function" then
			error("SystemBootstrap requires LifecycleManager.RegisterPreserved", 2)
		end
		modules.LifecycleManager.RegisterPreserved(PRESERVED_RUN_COUNTER_KEY, modules.SessionRunCounter)
		hasRegisteredPreservedRunCounter = true
	end

	local function rollbackPreservingSessionCounter(modules: Stage1Modules?, token: number): ()
		if not canContinuePreservingCleanup(token) then
			return
		end

		isRunning = false
		isInitialized = false
		presentationActive = false

		disconnectPresentationSubscription()

		if not canContinuePreservingCleanup(token) then
			return
		end

		if modules then
			pcall(function()
				modules.CameraPresentationController.Stop()
			end)
			if not canContinuePreservingCleanup(token) then
				return
			end

			pcall(function()
				modules.CameraModeDetector.Stop()
			end)
			if not canContinuePreservingCleanup(token) then
				return
			end

			pcall(function()
				modules.VisorActivation.Reset()
			end)
			if not canContinuePreservingCleanup(token) then
				return
			end

			pcall(function()
				modules.VisorShell.SetFrameVisible(false)
			end)
			if not canContinuePreservingCleanup(token) then
				return
			end

			pcall(function()
				modules.VisorShell.Destroy()
			end)
			if not canContinuePreservingCleanup(token) then
				return
			end

			pcall(function()
				modules.LifecycleManager.CleanupAll(true)
			end)
		end
	end

	local function rollbackFailedInitialization(modules: Stage1Modules?, token: number): ()
		if not canContinuePreservingCleanup(token) then
			isRunning = false
			isInitialized = false
			presentationActive = false
			return
		end
		rollbackPreservingSessionCounter(modules, token)
	end

	local function rollbackFailedRestart(modules: Stage1Modules?, token: number): ()
		if not canContinuePreservingCleanup(token) then
			isRunning = false
			isInitialized = false
			presentationActive = false
			return
		end
		rollbackPreservingSessionCounter(modules, token)
	end

	local function cleanupRestartRuntime(modules: Stage1Modules?, token: number): ()
		if not canContinuePreservingCleanup(token) then
			return
		end

		isRunning = false
		presentationActive = false

		disconnectPresentationSubscription()

		if not canContinuePreservingCleanup(token) then
			return
		end

		if modules then
			pcall(function()
				modules.CameraPresentationController.Stop()
			end)
			if not canContinuePreservingCleanup(token) then
				return
			end

			pcall(function()
				modules.CameraModeDetector.Stop()
			end)
			if not canContinuePreservingCleanup(token) then
				return
			end

			pcall(function()
				modules.VisorActivation.Reset()
			end)
			if not canContinuePreservingCleanup(token) then
				return
			end

			pcall(function()
				modules.VisorShell.SetFrameVisible(false)
			end)
			if not canContinuePreservingCleanup(token) then
				return
			end

			pcall(function()
				modules.VisorShell.Destroy()
			end)
			if not canContinuePreservingCleanup(token) then
				return
			end

			pcall(function()
				modules.LifecycleManager.CleanupAll(true)
			end)
		end
	end

	local function cleanupShutdownRuntime(modules: Stage1Modules?): ()
		isRunning = false
		isInitialized = false
		hasRegisteredPreservedRunCounter = false
		presentationActive = false

		disconnectPresentationSubscription()

		if modules then
			pcall(function()
				modules.CameraPresentationController.Stop()
			end)
			pcall(function()
				modules.CameraModeDetector.Stop()
			end)
			pcall(function()
				modules.VisorActivation.Reset()
			end)
			pcall(function()
				modules.VisorActivation.Destroy()
			end)
			pcall(function()
				modules.VisorShell.SetFrameVisible(false)
			end)
			pcall(function()
				modules.VisorShell.Destroy()
			end)
			pcall(function()
				modules.LifecycleManager.CleanupAll(false)
			end)
		end
	end

	local function bringUpRuntime(modules: Stage1Modules, token: number): ()
		if not isTokenValid(token, true) then
			error("SystemBootstrap aborted runtime bring-up because generation became invalid", 2)
		end

		registerPreservedRunCounter(modules)

		if not isTokenValid(token, true) then
			error("SystemBootstrap aborted runtime bring-up after preserved registration", 2)
		end

		local _ = modules.ScanIdentity
		local _ = modules.SnapshotSerializer

		ensureInitialShellAndActivationHidden(modules)

		if not isTokenValid(token, true) then
			error("SystemBootstrap aborted runtime bring-up after shell/activation setup", 2)
		end

		modules.CameraModeDetector.Start()

		if not isTokenValid(token, true) then
			error("SystemBootstrap aborted runtime bring-up after starting CameraModeDetector", 2)
		end

		bindPresentationCallback(modules, token)
		modules.CameraPresentationController.Start()

		if not isTokenValid(token, true) then
			error("SystemBootstrap aborted runtime bring-up after starting CameraPresentationController", 2)
		end

		local initialState = modules.CameraPresentationController.GetState()
		if initialState == "ENTERING_FIRST_PERSON" or initialState == "FIRST_PERSON_ACTIVE" then
			applyPresentationState(true, modules, token, true)
		end
	end

	function SystemBootstrap.Initialize(_self: any?): boolean
		if isShutdown then
			return false
		end
		if isInitialized or isRunning then
			return false
		end
		if isInitializing or isRestarting then
			return false
		end

		isInitializing = true
		generationToken += 1
		local myToken = generationToken

		local ok, err = pcall(function()
			local modules = cachedModules or loadOrderedModules()
			cachedModules = modules

			if not isTokenValid(myToken, true) then
				error("SystemBootstrap initialization invalidated before bring-up", 2)
			end

			bringUpRuntime(modules, myToken)

			if not isTokenValid(myToken, true) then
				error("SystemBootstrap initialization invalidated before recording execution start", 2)
			end

			if not hasRecordedInitialRun then
				modules.SessionRunCounter.RecordExecutionStart()
				hasRecordedInitialRun = true
			end

			if not isTokenValid(myToken, true) then
				error("SystemBootstrap initialization invalidated before commit", 2)
			end

			isInitialized = true
			isRunning = true
		end)

		isInitializing = false

		if not ok then
			warn(string.format("SystemBootstrap.Initialize failed: %s", tostring(err)))
			rollbackFailedInitialization(cachedModules, myToken)
			return false
		end

		return true
	end

	function SystemBootstrap.RestartSystem(_self: any?): boolean
		if isShutdown then
			return false
		end
		if isRestarting or isInitializing then
			return false
		end

		isRestarting = true
		isRunning = false
		generationToken += 1
		local myToken = generationToken

		local ok, err = pcall(function()
			local modules = cachedModules or loadOrderedModules()
			cachedModules = modules

			cleanupRestartRuntime(modules, myToken)

			if expectedTokenMismatchOrShutdown(myToken) then
				error("SystemBootstrap restart invalidated before bring-up", 2)
			end

			isInitializing = true
			local bringOk, bringErr = pcall(function()
				bringUpRuntime(modules, myToken)
			end)
			isInitializing = false

			if not bringOk then
				error(tostring(bringErr), 2)
			end

			if expectedTokenMismatchOrShutdown(myToken) then
				error("SystemBootstrap restart invalidated before commit", 2)
			end

			isInitialized = true
			isRunning = true
		end)

		isInitializing = false
		isRestarting = false

		if not ok then
			warn(string.format("SystemBootstrap.RestartSystem failed: %s", tostring(err)))
			rollbackFailedRestart(cachedModules, myToken)
			return false
		end

		return true
	end

	function SystemBootstrap.Shutdown(_self: any?): ()
		if isShutdown and not isRunning and not isInitializing and not isRestarting and unsubscribePresentation == nil then
			return
		end

		isShutdown = true
		generationToken += 1
		isRunning = false
		isInitialized = false
		isInitializing = false
		isRestarting = false

		local modules = cachedModules
		if not modules then
			local okLoad, loaded = pcall(loadOrderedModules)
			if okLoad then
				modules = loaded
				cachedModules = loaded
			end
		end

		cleanupShutdownRuntime(modules)
	end

	function SystemBootstrap.IsInitialized(_self: any?): boolean
		return isInitialized
	end

	function SystemBootstrap.IsRunning(_self: any?): boolean
		return isRunning
	end

	local _ = hasRegisteredPreservedRunCounter
	local _ = SystemBootstrap.RestartSystem
	local _ = SystemBootstrap.Shutdown
	local _ = SystemBootstrap.IsInitialized
	local _ = SystemBootstrap.IsRunning

	return SystemBootstrap
end

--
-- LOCAL ENTRY EXECUTION
--

local bootstrap = requireModule("SystemBootstrap")
local started = bootstrap.Initialize()
print("[VisorSystem main.luau] Initialize():", started)
