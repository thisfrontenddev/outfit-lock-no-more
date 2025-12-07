// Outfit Lock No More
// Allows changing outfit clothes through Equipment Ex even when quest outfits are equipped

@if(ModuleExists("EquipmentEx"))
import EquipmentEx.*

@if(ModuleExists("ModSettingsModule"))
import ModSettingsModule.*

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
// EquipmentEx's OutfitSystem.IsBlocked() blocks when AttachmentSlots.Outfit has
// an UnequipBlocked quest outfit. Since we can't wrap mod classes directly,
// we detect when the user interacts with the wardrobe (hover/click on slots)
// and clear the quest outfit at that moment, before EEX processes the action.
//
// We use OnHoverOver on the wardrobe widget - when user hovers over outfit slots,
// we clear the quest outfit. Then when they click, IsBlocked() passes.

// Watcher callback that monitors for wardrobe widget and registers callbacks
@if(ModuleExists("EquipmentEx"))
public class OLMN_WardrobeWatcher extends DelayCallback {
  private let m_controller: wref<gameuiInventoryGameController>;
  private let m_player: wref<GameObject>;
  private let m_active: Bool;
  private let m_registeredWidget: wref<inkWidget>;

  public static func Create(controller: ref<gameuiInventoryGameController>, player: ref<GameObject>) -> ref<OLMN_WardrobeWatcher> {
    let self = new OLMN_WardrobeWatcher();
    self.m_controller = controller;
    self.m_player = player;
    self.m_active = true;
    return self;
  }

  public func Stop() {
    this.m_active = false;
  }

  public func Call() {
    // Stop if watcher was deactivated or controller is gone
    if !this.m_active || !IsDefined(this.m_controller) || !IsDefined(this.m_player) {
      return;
    };

    let settings = UserSettingsSS.GetSS();
    if !IsDefined(settings) || !settings.modEnabled {
      this.Reschedule();
      return;
    };

    // Check if wardrobe widget exists
    let wardrobeWidget = this.m_controller.GetChildWidgetByPath(n"wardrobe");
    
    // Register callbacks if we have a widget and it's different from what we registered on
    // (widget changes when wardrobe is closed and reopened within same inventory session)
    if IsDefined(wardrobeWidget) && !Equals(wardrobeWidget, this.m_registeredWidget) {
      // Register press callback (fires on mouse down, BEFORE OnClick)
      // This clears the quest outfit right when user clicks, before EEX processes the click
      wardrobeWidget.RegisterToCallback(n"OnPress", this.m_controller, n"OLMN_OnWardrobeInteraction");
      this.m_registeredWidget = wardrobeWidget;
    };
    
    // Clear reference when wardrobe is closed so we re-register on next open
    if !IsDefined(wardrobeWidget) {
      this.m_registeredWidget = null;
    };

    this.Reschedule();
  }

  private func Reschedule() {
    if this.m_active && IsDefined(this.m_player) {
      GameInstance.GetDelaySystem(this.m_player.GetGame()).DelayCallback(this, 0.1, false);
    };
  }
}

// Store watcher reference on controller
@if(ModuleExists("EquipmentEx"))
@addField(gameuiInventoryGameController)
private let m_olmn_wardrobeWatcher: ref<OLMN_WardrobeWatcher>;

// Callback when user interacts with wardrobe (press/click on items)
@if(ModuleExists("EquipmentEx"))
@addMethod(gameuiInventoryGameController)
protected cb func OLMN_OnWardrobeInteraction(evt: ref<inkPointerEvent>) -> Bool {
  let settings = UserSettingsSS.GetSS();
  if !IsDefined(settings) || !settings.modEnabled {
    return false;
  };

  let player = this.GetPlayerControlledObject();
  if !IsDefined(player) {
    return false;
  };

  let game = player.GetGame();
  let transactionSystem = GameInstance.GetTransactionSystem(game);
  
  // Check if quest outfit exists in the attachment slot
  // We check every time in case a quest re-equipped the outfit
  let outfitItem = transactionSystem.GetItemInSlot(player, t"AttachmentSlots.Outfit");
  if IsDefined(outfitItem) && outfitItem.GetItemData().HasTag(n"UnequipBlocked") {
    // We need to clear from BOTH the attachment slot AND the equipment system
    // Just removing from attachment slot leaves it in equipment data
    
    // 1. Remove from attachment slot (visual)
    transactionSystem.RemoveItemFromSlot(player, t"AttachmentSlots.Outfit");
    
    // 2. Unequip from equipment system (data)
    let equipmentSystem = EquipmentSystem.GetInstance(player);
    if IsDefined(equipmentSystem) {
      let equipmentData = equipmentSystem.GetPlayerData(player);
      if IsDefined(equipmentData) {
        // Force unequip the outfit from the Outfit equipment area
        let outfitAreaIndex = equipmentData.GetEquipAreaIndex(gamedataEquipmentArea.Outfit);
        equipmentData.UnequipItem(outfitAreaIndex, 0, true);
      };
    };
  };

  // Enable outfit system if it was disabled by quests
  if IsDefined(this.m_outfitSystem) && this.m_outfitSystem.IsDisabled() {
    this.m_outfitSystem.Enable();
  };

  return false; // Don't consume the event, let EEX handle it too
}

// Re-enable outfit system when quests try to disable it
@if(ModuleExists("EquipmentEx"))
@wrapMethod(EquipmentSystemPlayerData)
public final func OnQuestDisableWardrobeSetRequest(request: ref<QuestDisableWardrobeSetRequest>) {
  wrappedMethod(request);

  let settings = UserSettingsSS.GetSS();
  if !IsDefined(settings) || !settings.modEnabled {
    return;
  };

  // Re-enable outfit system - we handle quest outfits ourselves
  if IsDefined(this.m_outfitSystem) {
    this.m_outfitSystem.Enable();
  };
}

// Start watcher when inventory opens
@if(ModuleExists("EquipmentEx"))
@wrapMethod(gameuiInventoryGameController)
protected cb func OnInitialize() -> Bool {
  let result = wrappedMethod();

  let settings = UserSettingsSS.GetSS();
  if !IsDefined(settings) || !settings.modEnabled {
    return result;
  };

  let player = this.GetPlayerControlledObject();
  if !IsDefined(player) {
    return result;
  };

  // Start wardrobe watcher - it will clear quest outfit only when wardrobe opens
  this.m_olmn_wardrobeWatcher = OLMN_WardrobeWatcher.Create(this, player);
  GameInstance.GetDelaySystem(player.GetGame()).DelayCallback(this.m_olmn_wardrobeWatcher, 0.05, false);

  return result;
}

// Stop watcher when inventory closes
@if(ModuleExists("EquipmentEx"))
@wrapMethod(gameuiInventoryGameController)
protected cb func OnUninitialize() -> Bool {
  if IsDefined(this.m_olmn_wardrobeWatcher) {
    this.m_olmn_wardrobeWatcher.Stop();
    this.m_olmn_wardrobeWatcher = null;
  };

  return wrappedMethod();
}
