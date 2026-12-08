using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class PlayerManager : MonoBehaviour
{
   public static PlayerManager instance;
    public player Player;
    private void Awake()
    {
        instance = this;    
    }
}
