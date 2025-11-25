public class OutfitLockHelper {

  public static func ShouldForceUnlock(controller: ref<InventoryItemDisplayController>) -> Bool {
    return OutfitLockHelper.IsWardrobeController(controller);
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
    return IsDefined(equipArea) && Equals(equipArea.Type(), gamedataEquipmentArea.Outfit);
  }

  public static func IsWardrobeController(controller: ref<InventoryItemDisplayController>) -> Bool {
    return IsDefined(controller) && OutfitLockHelper.IsWardrobeArea(controller.GetEquipmentArea());
  }

  private static func IsWardrobeArea(area: gamedataEquipmentArea) -> Bool {
    return Equals(area, gamedataEquipmentArea.Outfit);
  }

}

@wrapMethod(InventoryItemDisplayController)
public final func IsLocked() -> Bool {
  let locked = wrappedMethod();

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

  if blocked && OutfitLockHelper.ShouldIgnoreBlock(itemID) {
    return false;
  };

  return blocked;
}

@wrapMethod(gameuiInventoryGameController)
private final func UnequipItem(controller: ref<InventoryItemDisplayController>, const itemData: script_ref<InventoryItemData>) -> Void {
  if OutfitLockHelper.IsWardrobeController(controller) {
    this.m_InventoryManager.UnequipItem(controller.GetEquipmentArea(), controller.GetSlotIndex(), true);
    this.m_InventoryManager.RemoveInventoryItemFromCache(controller.GetItemID());
    return;
  };

  wrappedMethod(controller, itemData);
}

@wrapMethod(InventoryItemModeLogicController)
private final func UnequipItem(controller: ref<InventoryItemDisplayController>, const itemData: script_ref<InventoryItemData>) -> Void {
  if OutfitLockHelper.IsWardrobeController(controller) {
    this.m_InventoryManager.UnequipItem(controller.GetEquipmentArea(), controller.GetSlotIndex(), true);
    this.m_InventoryManager.RemoveInventoryItemFromCache(controller.GetItemID());
    return;
  };

  wrappedMethod(controller, itemData);
}

@wrapMethod(InventoryItemModeLogicController)
private final func IsUnequipBlocked(itemID: ItemID) -> Bool {
  let blocked = wrappedMethod(itemID);

  if blocked && OutfitLockHelper.ShouldIgnoreBlock(itemID) {
    return false;
  };

  return blocked;
}

