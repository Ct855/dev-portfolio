using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class CloneSkill : Skill
{
    [SerializeField] private GameObject clonePrefab;
    [SerializeField] private float cloneDuration;
    [SerializeField] private bool canAttack;
    public void CreateClone(Transform clonetransform)
    {
        GameObject newclone = Instantiate(clonePrefab);
        newclone.GetComponent<CloneSkillController>().SetUpClone(clonetransform,cloneDuration,canAttack);
    }
}
