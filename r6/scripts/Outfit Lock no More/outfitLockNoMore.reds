module OutfitLockNoMore

@if(ModuleExists("ModSettingsModule"))
import ModSettingsModule.*

@if(ModuleExists("EquipmentEx"))
import EquipmentEx.OutfitSystem

public class OutfitLockHelper {

  public static func ShouldForceUnlock(controller: ref<InventoryItemDisplayController>) -> Bool {
    let settings = UserSettingsSS.GetSS();
    if !IsDefined(settings) {
      return false;
    };

    // Always allow unlocking the Outfit slot itself
    if OutfitLockHelper.IsWardrobeController(controller) {
      return true;
    };

    // For individual clothing slots: if a quest outfit is equipped, don't unlock them
    // Player needs to remove the quest outfit first
    if OutfitLockHelper.IsQuestOutfitEquipped() {
      return false;
    };

    if settings.unlockQuestClothing && OutfitLockHelper.IsClothingController(controller) {
      return true;
    };

    return false;
  }

  public static func ShouldIgnoreBlock(itemID: ItemID) -> Bool {
    if !ItemID.IsValid(itemID) {
      return false;
    };

    let itemRecord = TweakDBInterface.GetItemRecord(ItemID.GetTDBID(itemID));
    if !IsDefined(itemRecord) {
      return false;
    };

    let equipArea = itemRecord.EquipArea();
    if !IsDefined(equipArea) {
      return false;
    };

    // Always allow unequipping items from the Outfit slot itself
    if Equals(equipArea.Type(), gamedataEquipmentArea.Outfit) {
      return true;
    };

    // Player needs to remove the quest outfit first
    if OutfitLockHelper.IsQuestOutfitEquipped() {
      return false;
    };

    let settings = UserSettingsSS.GetSS();
    if IsDefined(settings) && settings.unlockQuestClothing && OutfitLockHelper.IsClothingArea(equipArea.Type()) {
      return true;
    };

    return false;
  }

  public static func IsWardrobeController(controller: ref<InventoryItemDisplayController>) -> Bool {
    return IsDefined(controller) && OutfitLockHelper.IsWardrobeArea(controller.GetEquipmentArea());
  }

  public static func IsClothingController(controller: ref<InventoryItemDisplayController>) -> Bool {
    return IsDefined(controller) && OutfitLockHelper.IsClothingArea(controller.GetEquipmentArea());
  }

  private static func IsWardrobeArea(area: gamedataEquipmentArea) -> Bool {
    return Equals(area, gamedataEquipmentArea.Outfit);
  }

  private static func IsClothingArea(area: gamedataEquipmentArea) -> Bool {
    return Equals(area, gamedataEquipmentArea.Head)
        || Equals(area, gamedataEquipmentArea.Face)
        || Equals(area, gamedataEquipmentArea.InnerChest)
        || Equals(area, gamedataEquipmentArea.OuterChest)
        || Equals(area, gamedataEquipmentArea.Legs)
        || Equals(area, gamedataEquipmentArea.Feet);
  }

  // Check if a quest outfit is currently equipped (like the militech suit during the heist)
  public static func IsQuestOutfitEquipped() -> Bool {
    let player = GetPlayer(GetGameInstance());
    if !IsDefined(player) {
      return false;
    };

    let equipSystem = EquipmentSystem.GetInstance(player);
    if !IsDefined(equipSystem) {
      return false;
    };

    let playerData = equipSystem.GetPlayerData(player);
    if !IsDefined(playerData) {
      return false;
    };

    // Check if there's an item in the Outfit slot
    let outfitItemID = playerData.GetActiveItem(gamedataEquipmentArea.Outfit);
    if !ItemID.IsValid(outfitItemID) {
      return false;
    };

    // Check if the outfit is a quest item (has Quest or UnequipBlocked tag)
    let itemRecord = TweakDBInterface.GetItemRecord(ItemID.GetTDBID(outfitItemID));
    if !IsDefined(itemRecord) {
      return false;
    };

    return itemRecord.TagsContains(n"Quest") || itemRecord.TagsContains(n"UnequipBlocked");
  }

}

public class UserSettingsSS extends ScriptableSystem {
  @runtimeProperty("ModSettings.mod", "Outfit Lock No More")
  @runtimeProperty("ModSettings.displayName", "Mod enabled")
  @runtimeProperty("ModSettings.description", "Turn the mod on or off without uninstalling.")
  public let modEnabled: Bool = true;

  @runtimeProperty("ModSettings.mod", "Outfit Lock No More")
  @runtimeProperty("ModSettings.displayName", "Unlock quest clothing")
  @runtimeProperty("ModSettings.description", "Allow removing quest clothing like corpo lifepath starting outfit or Johnny's clothes.")
  public let unlockQuestClothing: Bool = true;

  public static func GetSS() -> ref<UserSettingsSS> =
    GameInstance.GetScriptableSystemsContainer(GetGameInstance()).Get(NameOf<UserSettingsSS>()) as UserSettingsSS

  @if(ModuleExists("ModSettingsModule"))
  private func RegisterModSettings() {
    ModSettings.RegisterListenerToClass(this);
  }

  @if(!ModuleExists("ModSettingsModule"))
  private func RegisterModSettings() {}

  @if(ModuleExists("ModSettingsModule"))
  private func UnregisterModSettings() {
    ModSettings.UnregisterListenerToClass(this);
  }

  @if(!ModuleExists("ModSettingsModule"))
  private func UnregisterModSettings() {}

  public func OnAttach() -> Void {
    this.RegisterModSettings();
  }

  public func OnDetach() -> Void {
    this.UnregisterModSettings();
  }
}

@wrapMethod(InventoryItemDisplayController)
public final func IsLocked() -> Bool {
  let locked = wrappedMethod();
  let settings = UserSettingsSS.GetSS();

  if !IsDefined(settings) {
    return locked;
  };

  if !settings.modEnabled {
    return locked;
  };

  if locked && OutfitLockHelper.ShouldForceUnlock(this) {
    this.m_isLocked = false;
    this.m_visibleWhenLocked = true;
    return false;
  };

  return locked;
}

@wrapMethod(gameuiInventoryGameController)
private final func IsUnequipBlocked(itemID: ItemID) -> Bool {
  let blocked = wrappedMethod(itemID);
  let settings = UserSettingsSS.GetSS();

  if !IsDefined(settings) {
    return blocked;
  };

  if !settings.modEnabled {
    return blocked;
  };

  if blocked && OutfitLockHelper.ShouldIgnoreBlock(itemID) {
    return false;
  };

  return blocked;
}

@wrapMethod(gameuiInventoryGameController)
private final func UnequipItem(controller: ref<InventoryItemDisplayController>, const itemData: script_ref<InventoryItemData>) -> Void {
  let settings = UserSettingsSS.GetSS();

  if !IsDefined(settings) {
    wrappedMethod(controller, itemData);
    return;
  };

  if !settings.modEnabled {
    wrappedMethod(controller, itemData);
    return;
  };

  let area = controller.GetEquipmentArea();
  let slotIndex = controller.GetSlotIndex();
  let itemID = controller.GetItemID();

  // Always allow unequipping from the Outfit slot itself
  if OutfitLockHelper.IsWardrobeController(controller) {
    this.m_InventoryManager.UnequipItem(area, slotIndex, true);
    this.m_InventoryManager.RemoveInventoryItemFromCache(itemID);
    return;
  };

  // Player needs to remove the quest outfit first
  if OutfitLockHelper.IsQuestOutfitEquipped() {
    wrappedMethod(controller, itemData);
    return;
  };

  if settings.unlockQuestClothing && OutfitLockHelper.IsClothingController(controller) {
    this.m_InventoryManager.UnequipItem(area, slotIndex, true);
    this.m_InventoryManager.RemoveInventoryItemFromCache(itemID);
    return;
  };

  wrappedMethod(controller, itemData);
}

@wrapMethod(InventoryItemModeLogicController)
private final func UnequipItem(controller: ref<InventoryItemDisplayController>, const itemData: script_ref<InventoryItemData>) -> Void {
  let settings = UserSettingsSS.GetSS();

  if !IsDefined(settings) {
    wrappedMethod(controller, itemData);
    return;
  };

  if !settings.modEnabled {
    wrappedMethod(controller, itemData);
    return;
  };

  let area = controller.GetEquipmentArea();
  let slotIndex = controller.GetSlotIndex();
  let itemID = controller.GetItemID();

  // Always allow unequipping from the Outfit slot itself
  if OutfitLockHelper.IsWardrobeController(controller) {
    this.m_InventoryManager.UnequipItem(area, slotIndex, true);
    this.m_InventoryManager.RemoveInventoryItemFromCache(itemID);
    return;
  };

  // Player needs to remove the quest outfit first
  if OutfitLockHelper.IsQuestOutfitEquipped() {
    wrappedMethod(controller, itemData);
    return;
  };

  if settings.unlockQuestClothing && OutfitLockHelper.IsClothingController(controller) {
    this.m_InventoryManager.UnequipItem(area, slotIndex, true);
    this.m_InventoryManager.RemoveInventoryItemFromCache(itemID);
    return;
  };

  wrappedMethod(controller, itemData);
}

@wrapMethod(InventoryItemModeLogicController)
private final func IsUnequipBlocked(itemID: ItemID) -> Bool {
  let blocked = wrappedMethod(itemID);
  let settings = UserSettingsSS.GetSS();

  if !IsDefined(settings) {
    return blocked;
  };

  if !settings.modEnabled {
    return blocked;
  };

  if blocked && OutfitLockHelper.ShouldIgnoreBlock(itemID) {
    return false;
  };

  return blocked;
}

// =============================================================================
// EquipmentEx Integration
// =============================================================================
// 
// EquipmentEx's OutfitSystem.IsBlocked() has two blocking conditions:
// 1. m_state.IsDisabled() - set when game sends QuestDisableWardrobeSetRequest
// 2. Item in AttachmentSlots.Outfit has "UnequipBlocked" tag
//
// We bypass condition 1 by re-enabling the outfit system.
// Condition 2 remains active - player must remove quest outfit first via base game
// inventory (which this mod already supports), then EquipmentEx will work.
//
// We enable the outfit system in multiple places to ensure it works:
// 1. When OnQuestDisableWardrobeSetRequest is called
// 2. When player opens inventory (in case systems weren't ready earlier)

@if(ModuleExists("EquipmentEx"))
@wrapMethod(EquipmentSystemPlayerData)
public final func OnQuestDisableWardrobeSetRequest(request: ref<QuestDisableWardrobeSetRequest>) {
  wrappedMethod(request);

  let settings = UserSettingsSS.GetSS();
  if !IsDefined(settings) || !settings.modEnabled {
    return;
  };

  let outfitSystem = OutfitSystem.GetInstance(this.m_owner.GetGame());
  if IsDefined(outfitSystem) {
    outfitSystem.Enable();
  };
}

// Also enable when inventory is opened, in case the above didn't work due to initialization order
@if(ModuleExists("EquipmentEx"))
@wrapMethod(gameuiInventoryGameController)
protected cb func OnInitialize() -> Bool {
  let result = wrappedMethod();

  let settings = UserSettingsSS.GetSS();
  if !IsDefined(settings) || !settings.modEnabled {
    return result;
  };

  // Enable outfit system if it's disabled but no blocked outfit is equipped
  let player = this.GetPlayerControlledObject();
  if IsDefined(player) {
    let outfitSystem = OutfitSystem.GetInstance(player.GetGame());
    if IsDefined(outfitSystem) && outfitSystem.IsDisabled() {
      // Check if there's actually a blocked outfit - if not, safe to enable
      let transactionSystem = GameInstance.GetTransactionSystem(player.GetGame());
      let outfitItem = transactionSystem.GetItemInSlot(player, t"AttachmentSlots.Outfit");
      let hasBlockedOutfit = IsDefined(outfitItem) && outfitItem.GetItemData().HasTag(n"UnequipBlocked");
      
      if !hasBlockedOutfit {
        outfitSystem.Enable();
      };
    };
  };

  return result;
}
