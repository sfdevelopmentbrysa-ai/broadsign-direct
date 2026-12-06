function setMultiSelectListFocus(elementId) {
   if(typeof elementId !== 'undefined') {
	   var divId = document.getElementById(elementId);
	   if(divId.classList.contains('slds-combobox-picklist')) {
		   divId.classList.remove("slds-combobox-picklist");
		   divId.classList.add('slds-is-open');
	   }
   }
}

function removeMultiSelectListFocus(elementId, uiListBoxId) {
   if(document.getElementById(uiListBoxId).querySelector(':hover') === null) {
	   var divId = document.getElementById(elementId);
	   if(divId.classList.contains('slds-is-open')) {
		   divId.classList.remove("slds-is-open");
		   divId.classList.add('slds-combobox-picklist');
	   }
   }
}

function removeSelectedValue(id, itemVal, avHidden, seHidden, inputId, uIListItemDiv, showMoreId) {
   selectOrUnselectValue(id, itemVal, avHidden, seHidden, inputId, uIListItemDiv, showMoreId);
}

function selectOrUnselectValue(id, itemVal, avHidden, seHidden, inputId, uIListItemDiv,showMoreId) {
   var divId = document.getElementById(id + '-' +  itemVal);
   
   if(divId.classList.contains('slds-is-selected')) {
	   divId.classList.remove("slds-is-selected");
	   setOptions(itemVal, false, avHidden, seHidden, inputId, uIListItemDiv, showMoreId, id);
   } else {
	   divId.classList.add('slds-is-selected');
	   setOptions(itemVal, true, avHidden, seHidden, inputId, uIListItemDiv, showMoreId, id);
	   
   }
   document.getElementById(inputId).focus();
}

function removeUIItem(showMoreId, uIListItemDiv, objSelected, avHidden, seHidden, inputId, id) {
   document.getElementById(uIListItemDiv).innerHTML = '';
   
   var mainDiv = document.createElement("div");
   mainDiv.className = "slds-grid slds-wrap";
   var count = 0;
   
   for(var key in objSelected) {
	   if(Object.keys(objSelected).length <= 1 ||count == 3) break;
	   var secondSpan = document.createElement("span");
	   secondSpan.className  = "slds-icon_container slds-pill__remove";
	   secondSpan.innerHTML = "<svg xmlns=\"http://www.w3.org/2000/svg\" class=\"slds-input__icon slds-icon_x-small slds-icon-text-default\" aria-hidden=\"true\" viewBox=\"0 0 24 24\"><path d=\"M14.3 11.7l6-6c.3-.3.3-.7 0-1l-.9-1c-.3-.2-.7-.2-1 0l-6 6.1c-.2.2-.5.2-.7 0l-6-6.1c-.3-.3-.7-.3-1 0l-1 1c-.2.2-.2.7 0 .9l6.1 6.1c.2.2.2.4 0 .6l-6.1 6.1c-.3.3-.3.7 0 1l1 1c.2.2.7.2.9 0l6.1-6.1c.2-.2.4-.2.6 0l6.1 6.1c.2.2.7.2.9 0l1-1c.3-.3.3-.7 0-1l-6-6c-.2-.2-.2-.5 0-.7z\" /></svg>";
	   secondSpan.innerHTML += "<span class=\"slds-assistive-text\">Press delete or backspace to remove</span>";
	   
	   var firstSpan = document.createElement("span");
	   firstSpan.className  = "slds-pill__label";
	   firstSpan.innerHTML = objSelected[key];
	   
	   var mainSpan = document.createElement("span");
	   mainSpan.className  = 'slds-pill';
	   mainSpan.style.width = "100%";
	   mainSpan.onclick = function() { removeSelectedValue(id, key, avHidden, seHidden, inputId, uIListItemDiv, showMoreId); };
	   
	   mainSpan.appendChild(firstSpan);
	   mainSpan.appendChild(secondSpan);
	   
	   var li = document.createElement("li");
	   li.className  = "slds-listbox__item";
	   li.appendChild(mainSpan);
	   
	   var colDiv = document.createElement("div");
	   colDiv.className = "slds-col";
	   colDiv.id = 'listItem-' + key;
	   colDiv.style.width = '50%';
	   colDiv.appendChild(li);
	   
	   mainDiv.appendChild(colDiv);
	   count++;
   }
   document.getElementById(uIListItemDiv).appendChild(mainDiv);
   
   if(Object.keys(objSelected).length <= 3) {
	   document.getElementById(showMoreId).style.display = 'none';
   } else {
	   document.getElementById(showMoreId).style.display = 'block';
   }
}

function setOptions(itemVal, isAdd, avHidden, seHidden, inputId, uIListItemDiv, showMoreId, id) {
   
   if(isAdd) {
	   var availableItems = JSON.parse(document.getElementById(avHidden).value);
	   var selectedItems = JSON.parse(document.getElementById(seHidden).value);
	   var selectedItemName = '', selectedItemVal = '';
	   var arrAvailable = '{';
	   var hasItems = false;
	   var objSelected = {};
	   
	   for(var e in availableItems) {
		   if(e != itemVal) {
			   arrAvailable += '"' + e + '":' + '"' + availableItems[e] + '",';
			   hasItems = true;
		   } else {
			   selectedItemName = availableItems[e];
			   selectedItemVal = e;
			   objSelected[e] = availableItems[e];
		   }
	   }
	   
	   if(hasItems) {
		   arrAvailable = arrAvailable.substring(0, arrAvailable.length - 1) + '}';
	   } else {
		   arrAvailable += '}';
	   }
	   document.getElementById(avHidden).value = arrAvailable;
	   
	   var arrSelected = '{';
	   var countSelectedItems = 1;
	   for(var e in selectedItems) {
		   arrSelected += '"' + e + '":' + '"' + selectedItems[e] + '",';
		   objSelected[e] = selectedItems[e];
		   countSelectedItems++;
	   }
	   
	   if(countSelectedItems > 1) {
		   arrSelected += '"' + selectedItemVal + '":"' + selectedItemName + '"}';
		   document.getElementById(inputId).value = countSelectedItems + ' Options Selected';
	   } else {
		   arrSelected += '"' + selectedItemVal + '":"' + selectedItemName + '"}';
		   document.getElementById(inputId).value = selectedItemName;
	   }
	   
	   document.getElementById(seHidden).value = arrSelected;
	   removeUIItem(showMoreId, uIListItemDiv, objSelected, avHidden, seHidden, inputId, id);
   } else {
	   var availableItems = document.getElementById(avHidden).value;
	   var selectedItems = JSON.parse(document.getElementById(seHidden).value);
	   var unSelectedItemName = '', unSelectedItemVal = '';
	   var arrSelected = '{';
	   var hasItems = false;
	   var countUnSelectedItems = 0;
	   var firstSelectedName = '';
	   var objSelected = {};
	   
	   for(var e in selectedItems) {
		   if(e != itemVal) {
			   arrSelected += '"' + e + '":' + '"' + selectedItems[e] + '",';
			   hasItems = true;
			   if(countUnSelectedItems < 1) {
				   firstSelectedName = selectedItems[e];
			   }
			   countUnSelectedItems++;
			   objSelected[e] = selectedItems[e];
		   } else {
			   unSelectedItemName = selectedItems[e];
			   unSelectedItemVal = e;
		   }
	   }
	   
	   if(hasItems) {
		   arrSelected = arrSelected.substring(0, arrSelected.length - 1) + '}';
	   } else {
		   arrSelected += '}';
	   }
	   
	   document.getElementById(seHidden).value = arrSelected;
	   
	   if(document.getElementById(avHidden).value == '{}') {
		   document.getElementById(avHidden).value = availableItems.substring(0, availableItems.length - 1) + '"' + unSelectedItemVal + '":"' + unSelectedItemName + '"}';
		   document.getElementById(inputId).value = '';
		} else {
		   document.getElementById(avHidden).value = availableItems.substring(0, availableItems.length - 1) + ',"' + unSelectedItemVal + '":"' + unSelectedItemName + '"}';
		   if(countUnSelectedItems > 1) {
			   document.getElementById(inputId).value = countUnSelectedItems + ' Options Selected';
		   } else {
			   document.getElementById(inputId).value = firstSelectedName;
		   }
		}
		
		removeUIItem(showMoreId, uIListItemDiv, objSelected, avHidden, seHidden, inputId, id);
   }
}