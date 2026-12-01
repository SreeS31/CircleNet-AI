package com.myaaptha.domain.network.dto;

public record NetworkRelationshipDto(Long id, String type, String visibilityScope, String contactPhone, String contactEmail,
    String visibilityCompany, Long relativeToUserId, String milestoneDate, String dateOfBirth, String dateOfDeath,
    NetworkPersonDto person, Long coParentUserId) {
  public NetworkRelationshipDto(Long id,String type,String visibilityScope,String contactPhone,String contactEmail,String visibilityCompany,Long relativeToUserId,String milestoneDate,String dateOfBirth,String dateOfDeath,NetworkPersonDto person){this(id,type,visibilityScope,contactPhone,contactEmail,visibilityCompany,relativeToUserId,milestoneDate,dateOfBirth,dateOfDeath,person,null);}
}
